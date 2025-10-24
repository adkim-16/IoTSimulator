defmodule AppWeb.DeviceControlLive.DeviceOperations do
  @moduledoc """
  Handles device operations like adding, removing, and selecting devices.
  """

  alias AppBackend.Simulations
  alias AppBackend.Simulations.{Simulation, SimulationState}
  alias AppBackend.MQTT.Publisher
  alias AppWeb.DeviceControlLive.Pagination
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

  def remove_selected_devices(socket) do
    selected_devices =
      socket.assigns.all_devices
      |> Enum.filter(fn device -> Map.get(device, "selected", false) end)

    if length(selected_devices) > 0 do
      case Simulations.get_simulation(socket.assigns.simulation_id) do
        nil ->
          Phoenix.Component.assign(socket, message: "Simulation not found")

        _simulation ->
          new_total_count = max(0, socket.assigns.device_count - length(selected_devices))

          AppBackend.MQTT.Publisher.set_device_count(
            socket.assigns.simulation_id,
            new_total_count
          )

          SimulationState.update_device_count(socket.assigns.simulation_id, new_total_count)

          Phoenix.Component.assign(socket,
            show_actions_dropdown: false,
            message: "Removed #{length(selected_devices)} device(s)"
          )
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

  defp parse_add_quantities(device_models, params) do
    device_models
    |> Enum.map(fn model ->
      quantity_str = params["add_#{model.id}"] || "0"

      case Integer.parse(quantity_str) do
        {quantity, ""} when quantity > 0 -> {model.id, quantity}
        _ -> nil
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
            new_total_count = Simulation.device_count(updated_simulation)
            Publisher.set_device_count(socket.assigns.simulation_id, new_total_count)
            SimulationState.update_device_count(socket.assigns.simulation_id, new_total_count)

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
end
