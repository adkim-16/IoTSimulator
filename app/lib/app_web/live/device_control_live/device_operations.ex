defmodule AppWeb.DeviceControlLive.DeviceOperations do
  @moduledoc """
  Handles device operations like adding, removing, and selecting devices.
  """

  alias AppBackend.Simulations
  alias AppBackend.Simulations.{Simulation, SimulationState}
  alias AppBackend.MQTT.Publisher
  alias AppBackend.Devices.FrequencyFormatter
  alias AppWeb.DeviceControlLive.Pagination
  alias AppWeb.DeviceControlLive.State, as: LiveState
  require Logger

  def add_devices(socket, params) do
    Logger.info("Add devices event received with params: #{inspect(params)}")

    add_quantities = parse_add_quantities(socket.assigns.device_models, params)

    if map_size(add_quantities) > 0 do
      perform_add_devices(socket, add_quantities)
    else
      Phoenix.Component.assign(socket,
        message: "Please specify at least one device to add",
        show_add_devices_modal: false
      )
    end
  end

  def save_simulation(socket) do
    simulation_id = socket.assigns.simulation_id

    case Simulations.get_simulation(simulation_id) do
      nil ->
        Phoenix.Component.assign(socket, message: "Simulation not found")

      simulation ->
        current_quantities =
          socket.assigns.device_value_map
          |> Map.values()
          |> Enum.reduce(%{}, fn device, acc ->
            type = device["type"] || "default"
            Map.update(acc, type, 1, &(&1 + 1))
          end)

        case Simulations.update_simulation(simulation.id, %{model_quantities: current_quantities}) do
          {:ok, updated_simulation} ->
            SimulationState.update_model_quantities(simulation_id, current_quantities)

            Phoenix.PubSub.broadcast(
              AppBackend.PubSub,
              "simulations",
              {:simulation_updated, updated_simulation}
            )

            total = Enum.reduce(current_quantities, 0, fn {_type, qty}, acc -> acc + qty end)

            Phoenix.Component.assign(socket,
              message: "Simulation saved (#{total} device(s))."
            )

          {:error, changeset} ->
            Phoenix.Component.assign(socket,
              message: "Failed to save simulation: #{inspect(changeset.errors)}"
            )
        end
    end
  end

  def remove_selected_devices(socket) do
    # Get selected devices from the original device_value_map (not filtered all_devices)
    # This ensures we're removing from the actual source of truth
    selected_devices =
      socket.assigns.device_value_map
      |> Map.values()
      |> Enum.filter(fn device ->
        selected = Map.get(device, "selected", false)
        Logger.info("Device #{device["id"]} selected: #{selected}")
        selected
      end)

    Logger.info("Found #{length(selected_devices)} selected devices to remove: #{inspect(Enum.map(selected_devices, & &1["id"]))}")

    if length(selected_devices) > 0 do
      case Simulations.get_simulation(socket.assigns.simulation_id) do
        nil ->
          Phoenix.Component.assign(socket, message: "Simulation not found")

        simulation ->
          # Get the IDs of devices to remove (as strings for consistency)
          device_ids_to_remove =
            selected_devices
            |> Enum.map(fn device -> to_string(device["id"]) end)
            |> Enum.uniq()

          Logger.info("Removing device IDs: #{inspect(device_ids_to_remove)}")

          # Calculate new total count
          new_total_count = max(0, socket.assigns.device_count - length(selected_devices))

          # Update database simulation model_quantities
          # We need to update the model_quantities to reflect the removal
          # Since we're removing specific devices, we need to adjust model counts
          updated_model_quantities =
            Enum.reduce(selected_devices, simulation.model_quantities, fn device, acc ->
              # Use device_type field which contains the full model key (e.g., "hvac_fan_001")
              device_type = device["device_type"] || device["type"] || "default"

              # Decrement count for this device type, but don't go below 0
              Map.update(acc, device_type, 0, fn current_count ->
                max(0, current_count - 1)
              end)
            end)

          # Update simulation in database
          case Simulations.update_simulation(simulation.id, %{
                 model_quantities: updated_model_quantities
               }) do
            {:ok, updated_simulation} ->
              # Send MQTT command to update simulator first
              AppBackend.MQTT.Publisher.set_device_count(
                socket.assigns.simulation_id,
                new_total_count
              )

              # Remove devices and renumber remaining devices sequentially
              # This removes the selected devices and renumbers the rest properly
              # Do this before updating model_quantities to ensure proper state
              SimulationState.remove_devices_and_renumber(
                socket.assigns.simulation_id,
                device_ids_to_remove
              )

              # Update model_quantities in SimulationState so device types are correct
              # Only update if there are still devices remaining
              if new_total_count > 0 do
                SimulationState.update_model_quantities(
                  socket.assigns.simulation_id,
                  updated_simulation.model_quantities
                )
              end

              # Fetch the updated state immediately and update the socket
              # This ensures the UI reflects the removal immediately
              # Small delay to ensure the async cast has been processed
              Process.sleep(5)
              updated_state = SimulationState.get_state(socket.assigns.simulation_id)

              socket =
                case updated_state do
                  {:error, _} ->
                    # If state fetch fails, just update message and rely on PubSub
                    Phoenix.Component.assign(socket,
                      show_actions_dropdown: false,
                      message: "Removed #{length(selected_devices)} device(s). Devices renumbered."
                    )

                  state when is_map(state) ->
                    # Use handle_full_state_update to properly refresh all socket state
                    socket
                    |> LiveState.handle_full_state_update(state)
                    |> Phoenix.Component.assign(
                      show_actions_dropdown: false,
                      message: "Removed #{length(selected_devices)} device(s). Devices renumbered."
                    )
                end

              # Broadcast simulation update
              Phoenix.PubSub.broadcast(
                AppBackend.PubSub,
                "simulations",
                {:simulation_updated, updated_simulation}
              )

              socket

            {:error, changeset} ->
              Phoenix.Component.assign(socket,
                show_actions_dropdown: false,
                message: "Failed to remove devices: #{inspect(changeset.errors)}"
              )
          end
      end
    else
      Phoenix.Component.assign(socket,
        show_actions_dropdown: false,
        message: "No devices selected"
      )
    end
  end

  def toggle_device_selection(socket, device_id) do
    updated_device_value_map =
      case Map.get(socket.assigns.device_value_map, device_id) do
        nil ->
          socket.assigns.device_value_map

        device ->
          updated_device = Map.put(device, "selected", !Map.get(device, "selected", false))

          SimulationState.update_device(
            socket.assigns.simulation_id,
            device_id,
            %{"selected" => updated_device["selected"]}
          )

          Map.put(socket.assigns.device_value_map, device_id, updated_device)
      end

    updated_all_devices =
      Enum.map(socket.assigns.all_devices, fn device ->
        if device["id"] == device_id do
          Map.get(updated_device_value_map, device_id, device)
        else
          device
        end
      end)

    paginated_list =
      Pagination.paginate_list(
        updated_all_devices,
        socket.assigns.current_page,
        socket.assigns.page_size
      )

    Phoenix.Component.assign(socket,
      device_value_map: updated_device_value_map,
      all_devices: updated_all_devices,
      device_value_list: paginated_list
    )
  end

  def select_all(socket) do
    # Select only the filtered/shown devices
    filtered_device_ids =
      socket.assigns.all_devices
      |> Enum.map(fn device -> device["id"] end)

    updated_device_value_map =
      Enum.reduce(filtered_device_ids, socket.assigns.device_value_map, fn device_id, acc ->
        device = Map.get(acc, device_id)
        if device do
          updated_device = Map.put(device, "selected", true)

          SimulationState.update_device(
            socket.assigns.simulation_id,
            device_id,
            %{"selected" => true}
          )

          Map.put(acc, device_id, updated_device)
        else
          acc
        end
      end)

    updated_all_devices =
      Enum.map(socket.assigns.all_devices, fn device ->
        Map.get(updated_device_value_map, device["id"], device)
      end)

    paginated_list =
      Pagination.paginate_list(
        updated_all_devices,
        socket.assigns.current_page,
        socket.assigns.page_size
      )

    Phoenix.Component.assign(socket,
      device_value_map: updated_device_value_map,
      all_devices: updated_all_devices,
      device_value_list: paginated_list,
      show_actions_dropdown: false,
      message: "Selected all #{length(filtered_device_ids)} device(s)"
    )
  end

  def deselect_all(socket) do
    # Deselect only the filtered/shown devices
    filtered_device_ids =
      socket.assigns.all_devices
      |> Enum.map(fn device -> device["id"] end)

    updated_device_value_map =
      Enum.reduce(filtered_device_ids, socket.assigns.device_value_map, fn device_id, acc ->
        device = Map.get(acc, device_id)
        if device do
          updated_device = Map.put(device, "selected", false)

          SimulationState.update_device(
            socket.assigns.simulation_id,
            device_id,
            %{"selected" => false}
          )

          Map.put(acc, device_id, updated_device)
        else
          acc
        end
      end)

    updated_all_devices =
      Enum.map(socket.assigns.all_devices, fn device ->
        Map.get(updated_device_value_map, device["id"], device)
      end)

    paginated_list =
      Pagination.paginate_list(
        updated_all_devices,
        socket.assigns.current_page,
        socket.assigns.page_size
      )

    Phoenix.Component.assign(socket,
      device_value_map: updated_device_value_map,
      all_devices: updated_all_devices,
      device_value_list: paginated_list,
      show_actions_dropdown: false,
      message: "Deselected all #{length(filtered_device_ids)} device(s)"
    )
  end

  defp parse_add_quantities(device_models, params) do
    device_models
    |> Enum.map(fn model ->
      quantity_str =
        (params["add_#{model.id}"] || "0")
        |> to_string()
        |> String.trim()

      case quantity_str do
        "" -> nil
        "0" -> nil
        str ->
          case Integer.parse(str) do
            {quantity, _} when quantity > 0 -> {model.id, quantity}
            _ -> nil
          end
      end
    end)
    |> Enum.filter(& &1)
    |> Enum.into(%{})
  end

  defp perform_add_devices(socket, add_quantities) do
    case Simulations.get_simulation(socket.assigns.simulation_id) do
      nil ->
        Phoenix.Component.assign(socket,
          message: "Simulation not found",
          show_add_devices_modal: false
        )

      simulation ->
        new_model_quantities =
          Enum.reduce(add_quantities, simulation.model_quantities, fn {model_id, add_count},
                                                                      acc ->
            Map.put(acc, model_id, Map.get(acc, model_id, 0) + add_count)
          end)

        case Simulations.update_simulation(simulation.id, %{
               model_quantities: new_model_quantities
             }) do
          {:ok, updated_simulation} ->
            # Use current state's device_count as base, not database calculation
            # This ensures we're adding to the actual current count (after any removals)
            current_state = SimulationState.get_state(socket.assigns.simulation_id)
            current_count = case current_state do
              {:ok, state} -> state.device_count
              _ -> socket.assigns.device_count
            end

            # Calculate new count from current state + number of devices being added
            devices_to_add = Enum.sum(Map.values(add_quantities))
            new_total_count = current_count + devices_to_add

            Publisher.set_device_count(socket.assigns.simulation_id, new_total_count)
            SimulationState.update_device_count(socket.assigns.simulation_id, new_total_count, add_quantities)

            # Update model_quantities in SimulationState so device types are correct
            SimulationState.update_model_quantities(
              socket.assigns.simulation_id,
              updated_simulation.model_quantities
            )

            Phoenix.PubSub.broadcast(
              AppBackend.PubSub,
              "simulations",
              {:simulation_updated, updated_simulation}
            )

            Phoenix.Component.assign(socket,
              show_add_devices_modal: false,
              add_device_quantities: %{},
              message: "Added devices successfully!"
            )

          {:error, changeset} ->
            Phoenix.Component.assign(socket,
              message: "Failed to add devices: #{inspect(changeset.errors)}",
              show_add_devices_modal: false
            )
        end
    end
  end

  @doc """
  Toggles on selected devices
  """
  def toggle_devices(socket, action) when action in [:on, :off, :reset] do
    sim_id = socket.assigns.simulation_id
    selected_device_ids = get_selected_devices(socket)

    Enum.each(selected_device_ids, fn device_id ->
      payload = Publisher.build_control_payload(action)
      Publisher.send_control_message(sim_id, device_id, payload)

      # Also update backend state optimistically
      status_map = case action do
        :on -> %{"status" => "🌐 Online"}
        :off -> %{"status" => "🔴 Offline"}
        :reset -> %{}  # Reset handled by reset_devices function, device generates new value
      end

      # Only update if not reset (reset is handled separately)
      if action != :reset do
        SimulationState.update_device(sim_id, device_id, status_map)
      end
    end)

    # Deselect all selected devices after action
    deselect_selected_devices(socket, selected_device_ids)
  end

  def configure_frequency(socket, seconds) do
    sim_id = socket.assigns.simulation_id
    selected_device_ids = get_selected_devices(socket)

    # Format frequency for display
    formatted_frequency = FrequencyFormatter.format_frequency(seconds)

    Enum.each(selected_device_ids, fn device_id ->
      payload = Publisher.build_control_payload(:config_freq, seconds)
      Publisher.send_control_message(sim_id, device_id, payload)

      # Also update backend state optimistically with formatted frequency
      SimulationState.update_device(sim_id, device_id, %{"frequency" => formatted_frequency})
    end)

    # Deselect all selected devices after action
    deselect_selected_devices(socket, selected_device_ids)
  end

  @doc """
  Resets selected devices according to UC15.
  Validates selection, sends reset requests, updates state, and handles errors.
  """
  def reset_devices(socket) do
    selected_device_ids = get_selected_devices(socket)

    # Step 5: Validate that at least one device is selected
    if length(selected_device_ids) == 0 do
      Phoenix.Component.assign(socket,
        message: "Select at least one device.",
        show_actions_dropdown: false
      )
    else
      sim_id = socket.assigns.simulation_id

      # Step 6-7: Send reset requests to all selected devices
      # Track results for error handling
      results =
        Enum.map(selected_device_ids, fn device_id ->
          try do
            payload = Publisher.build_control_payload(:reset)
            result = Publisher.send_control_message(sim_id, device_id, payload)

            # Device will generate and publish a new random value immediately
            # Backend will receive the value update via MQTT and update state automatically
            # No need for optimistic update - device handles value generation

            {device_id, :ok, result}
          rescue
            e ->
              Logger.error("[DeviceOperations] Error resetting device #{device_id}: #{inspect(e)}")
              {device_id, :error, e}
          catch
            :exit, reason ->
              Logger.error("[DeviceOperations] Device #{device_id} unreachable: #{inspect(reason)}")
              {device_id, :unreachable, reason}
          end
        end)

      # Step 8: Process results and determine message
      {successful, failed, unreachable} =
        Enum.reduce(results, {[], [], []}, fn {device_id, status, _reason}, {ok, err, unreach} ->
          case status do
            :ok -> {[device_id | ok], err, unreach}
            :unreachable -> {ok, err, [device_id | unreach]}
            :error -> {ok, [device_id | err], unreach}
          end
        end)

      # Build appropriate message based on results
      message = build_reset_message(successful, failed, unreachable, length(selected_device_ids))

      # Step 9: Update socket with message, close dropdown, and deselect devices
      socket
      |> Phoenix.Component.assign(
        message: message,
        show_actions_dropdown: false
      )
      |> deselect_selected_devices(selected_device_ids)
    end
  end

  # Helper to build reset result message
  defp build_reset_message(successful, failed, unreachable, total_count) do
    success_count = length(successful)
    unreachable_count = length(unreachable)
    failed_count = length(failed)

    cond do
      # All successful
      success_count == total_count and unreachable_count == 0 and failed_count == 0 ->
        "Reset completed successfully."

      # Some unreachable but no system errors
      unreachable_count > 0 and failed_count == 0 ->
        unreachable_list = Enum.join(unreachable, ", ")
        "Reset request failed for devices that are offline/unreachable: #{unreachable_list}"

      # System errors occurred
      failed_count > 0 ->
        "Unable to send reset request at this time. Please try again later."

      # Mixed results
      true ->
        parts = []
        parts = if success_count > 0, do: ["#{success_count} device(s) reset successfully" | parts], else: parts
        parts = if unreachable_count > 0, do: ["#{unreachable_count} device(s) unreachable" | parts], else: parts
        parts = if failed_count > 0, do: ["#{failed_count} device(s) failed" | parts], else: parts
        Enum.join(parts, ". ")
    end
  end

  # def toggle_devices(socket, status) do
  #   # Get all selected devices
  #   selected_devices =
  #     socket.assigns.device_value_map
  #     |> Map.values()
  #     |> Enum.filter(& &1["selected"])

  #   if length(selected_devices) == 0 do
  #     Phoenix.Component.assign(socket,
  #       message: "No devices selected. Please select devices first.",
  #       show_actions_dropdown: false
  #     )
  #   else
  #     # Send control message to each selected device
  #     Enum.each(selected_devices, fn device ->
  #       device_id = device["id"]
  #       Logger.info("[DeviceOperations] Sending control (#{status}) to device #{device_id}")

  #       AppBackend.MQTT.Publisher.send_control_message(
  #         socket.assigns.simulation_id,
  #         device_id,
  #         status
  #       )
  #     end)

  #     Phoenix.Component.assign(socket,
  #       message: "Control message sent to #{length(selected_devices)} device(s). Waiting for acknowledgments...",
  #       show_actions_dropdown: false
  #     )
  #   end
  # end

  # @doc """
  # Sends a control message to selected devices
  # """
  # def send_control_message(socket, payload) do
  #   # Get all selected devices
  #   selected_devices =
  #     socket.assigns.device_value_map
  #     |> Map.values()
  #     |> Enum.filter(& &1["selected"])

  #   if length(selected_devices) == 0 do
  #     Phoenix.Component.assign(socket,
  #       message: "No devices selected. Please select devices first.",
  #       show_actions_dropdown: false
  #     )
  #   else
  #     # Send control message to each selected device
  #     Enum.each(selected_devices, fn device ->
  #       device_id = device["id"]
  #       Logger.info("[DeviceOperations] Sending control to device #{device_id}")

  #       AppBackend.MQTT.Publisher.send_control_message(
  #         socket.assigns.simulation_id,
  #         device_id,
  #         payload
  #       )
  #     end)

  #     Phoenix.Component.assign(socket,
  #       message: "Control message sent to #{length(selected_devices)} device(s). Waiting for acknowledgments...",
  #       show_actions_dropdown: false
  #     )
  #   end
  # end
  def get_selected_devices(socket) do
    socket.assigns.device_value_map
    |> Enum.filter(fn {_id, dev} ->
      Map.get(dev, "selected", false) == true
    end)
    |> Enum.map(fn {id, _dev} -> id end)
  end

  # Helper to deselect specific devices after an action
  defp deselect_selected_devices(socket, device_ids) when is_list(device_ids) do
    updated_device_value_map =
      Enum.reduce(device_ids, socket.assigns.device_value_map, fn device_id, acc ->
        device = Map.get(acc, device_id)
        if device do
          updated_device = Map.put(device, "selected", false)

          # Update in SimulationState
          SimulationState.update_device(
            socket.assigns.simulation_id,
            device_id,
            %{"selected" => false}
          )

          Map.put(acc, device_id, updated_device)
        else
          acc
        end
      end)

    # Update all_devices list
    updated_all_devices =
      Enum.map(socket.assigns.all_devices, fn device ->
        Map.get(updated_device_value_map, device["id"], device)
      end)

    # Update paginated list
    paginated_list =
      Pagination.paginate_list(
        updated_all_devices,
        socket.assigns.current_page,
        socket.assigns.page_size
      )

    Phoenix.Component.assign(socket,
      device_value_map: updated_device_value_map,
      all_devices: updated_all_devices,
      device_value_list: paginated_list
    )
  end
end
