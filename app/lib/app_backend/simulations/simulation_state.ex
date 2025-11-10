defmodule AppBackend.Simulations.SimulationState do
  use GenServer
  require Logger

  alias AppBackend.Simulations
  alias AppBackend.Simulations.{Simulation, SimulationRegistry}

  @moduledoc """
  Manages persistent state for a single simulation.
  One GenServer per running simulation.
  """

  # Client API

  def start_link(simulation_id) do
    GenServer.start_link(__MODULE__, simulation_id, name: via_tuple(simulation_id))
  end

  def get_state(simulation_id) do
    # Normalize to integer
    sim_id = normalize_simulation_id(simulation_id)

    try do
      GenServer.call(via_tuple(sim_id), :get_state, 5000)
    catch
      :exit, {:noproc, _} ->
        Logger.warning("[SimulationState] GenServer not found for simulation #{sim_id}")
        {:error, :not_found}

      :exit, {:timeout, _} ->
        {:error, :timeout}
    end
  end

  def update_device(simulation_id, device_id, device_data) do
    sim_id = normalize_simulation_id(simulation_id)
    GenServer.cast(via_tuple(sim_id), {:update_device, device_id, device_data})
  end

  def add_devices(simulation_id, devices) do
    sim_id = normalize_simulation_id(simulation_id)
    GenServer.cast(via_tuple(sim_id), {:add_devices, devices})
  end

  def remove_device(simulation_id, device_id) do
    sim_id = normalize_simulation_id(simulation_id)
    GenServer.cast(via_tuple(sim_id), {:remove_device, device_id})
  end

  def update_device_count(simulation_id, count) do
    sim_id = normalize_simulation_id(simulation_id)
    GenServer.cast(via_tuple(sim_id), {:update_device_count, count, nil})
  end

  def update_device_count(simulation_id, count, add_quantities) do
    sim_id = normalize_simulation_id(simulation_id)
    GenServer.cast(via_tuple(sim_id), {:update_device_count, count, add_quantities})
  end

  def update_model_quantities(simulation_id, model_quantities) do
    sim_id = normalize_simulation_id(simulation_id)
    GenServer.cast(via_tuple(sim_id), {:update_model_quantities, model_quantities})
  end

  def remove_devices_and_renumber(simulation_id, device_ids_to_remove) do
    sim_id = normalize_simulation_id(simulation_id)
    GenServer.cast(via_tuple(sim_id), {:remove_devices_and_renumber, device_ids_to_remove})
  end

  def simulation_exists?(simulation_id) do
    sim_id = normalize_simulation_id(simulation_id)

    case Registry.lookup(SimulationRegistry, sim_id) do
      [{_pid, _}] -> true
      [] -> false
    end
  end

  # Server Callbacks

  @impl true
  def init(simulation_id) do
    Logger.info("[SimulationState] Initializing state for simulation #{simulation_id}")

    # Subscribe to device updates for this simulation
    Phoenix.PubSub.subscribe(AppBackend.PubSub, "device_updates:#{simulation_id}")

    # Load initial state from DB
    simulation = Simulations.get_simulation(simulation_id)

    device_count =
      case simulation do
        nil -> 0
        sim -> Simulation.device_count(sim)
      end

    model_quantities =
      case simulation do
        nil -> %{}
        sim -> sim.model_quantities || %{}
      end

    # Initialize devices with proper data using model_quantities for type distribution
    device_value_list =
      1..device_count
      |> Enum.map(fn n ->
        %{
          "id" => to_string(n),
          "location" => generate_location(n),
          "status" => generate_status(n),
          "battery" => generate_battery(n),
          "frequency" => generate_frequency(n),
          "type" => get_device_type_for_index(n, model_quantities),
          "value" => generate_value(n),
          "last_updated" => DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M:%S"),
          "selected" => false
        }
      end)

    device_value_map =
      device_value_list
      |> Enum.map(&{&1["id"], &1})
      |> Enum.into(%{})

    state = %{
      simulation_id: simulation_id,
      device_count: device_count,
      device_status: %{},
      device_value_map: device_value_map,
      device_value_list: device_value_list,
      model_quantities: model_quantities,
      last_updated: DateTime.utc_now()
    }

    Logger.info("[SimulationState] Initialized with #{device_count} devices")

    {:ok, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    Logger.debug("[SimulationState] Returning state for simulation #{state.simulation_id}")
    {:reply, state, state}
  end

  @impl true
  def handle_cast({:update_device, device_id, device_data}, state) do
    device_id_str = to_string(device_id)

    updated_device =
      Map.merge(
        Map.get(state.device_value_map, device_id_str, %{"id" => device_id_str}),
        device_data
        |> Enum.map(fn {k, v} -> {to_string(k), v} end)
        |> Enum.into(%{})
        |> Map.put("id", device_id_str)
        |> Map.put("last_updated", DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M:%S"))
      )

    updated_map = Map.put(state.device_value_map, device_id_str, updated_device)
    updated_list = Map.values(updated_map) |> Enum.sort_by(&safe_string_to_integer(&1["id"]))

    new_state = %{
      state
      | device_value_map: updated_map,
        device_value_list: updated_list,
        last_updated: DateTime.utc_now()
    }

    # Broadcast state change to all connected LiveViews
    Phoenix.PubSub.broadcast(
      AppBackend.PubSub,
      "simulation_state:#{state.simulation_id}",
      {:state_updated, new_state}
    )

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:add_devices, devices}, state) do
    new_devices =
      Enum.map(devices, fn device ->
        device
        |> Map.put("id", to_string(device["id"]))
        |> Map.put("selected", false)
        |> Map.put("last_updated", DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M:%S"))
      end)

    updated_map =
      Enum.reduce(new_devices, state.device_value_map, fn device, acc ->
        Map.put(acc, device["id"], device)
      end)

    updated_list = Map.values(updated_map) |> Enum.sort_by(&safe_string_to_integer(&1["id"]))

    new_state = %{
      state
      | device_value_map: updated_map,
        device_value_list: updated_list,
        device_count: map_size(updated_map),
        last_updated: DateTime.utc_now()
    }

    Phoenix.PubSub.broadcast(
      AppBackend.PubSub,
      "simulation_state:#{state.simulation_id}",
      {:state_updated, new_state}
    )

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:remove_device, device_id}, state) do
    device_id_str = to_string(device_id)
    updated_map = Map.delete(state.device_value_map, device_id_str)
    updated_list = Map.values(updated_map) |> Enum.sort_by(&safe_string_to_integer(&1["id"]))

    new_state = %{
      state
      | device_value_map: updated_map,
        device_value_list: updated_list,
        device_count: map_size(updated_map),
        last_updated: DateTime.utc_now()
    }

    Phoenix.PubSub.broadcast(
      AppBackend.PubSub,
      "simulation_state:#{state.simulation_id}",
      {:state_updated, new_state}
    )

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:update_device_count, count, add_quantities}, state) do
    model_quantities = state.model_quantities || %{}
    current_count = state.device_count

    if count > current_count do
      new_device_ids = (current_count + 1)..count

      type_sequence = build_type_sequence(add_quantities)

      new_devices =
        Enum.with_index(new_device_ids, fn n, idx ->
          device_id = to_string(n)
          device_type =
            if length(type_sequence) > 0 do
              Enum.at(type_sequence, idx) || generate_device_type(n)
            else
              get_device_type_for_index(n, model_quantities)
            end

          %{
            "id" => device_id,
            "location" => generate_location(n),
            "status" => generate_status(n),
            "battery" => generate_battery(n),
            "frequency" => generate_frequency(n),
            "type" => device_type,
            "value" => generate_value(n),
            "last_updated" => DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M:%S"),
            "selected" => false
          }
        end)

      updated_map =
        Enum.reduce(new_devices, state.device_value_map, fn device, acc ->
          Map.put(acc, device["id"], device)
        end)

      updated_list =
        state.device_value_list ++ new_devices

      new_state = %{
        state
        | device_count: count,
          device_value_map: updated_map,
          device_value_list: updated_list,
          last_updated: DateTime.utc_now()
      }

      Phoenix.PubSub.broadcast(
        AppBackend.PubSub,
        "simulation_state:#{state.simulation_id}",
        {:state_updated, new_state}
      )

      {:noreply, new_state}
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:update_model_quantities, model_quantities}, state) do
    simulation = Simulations.get_simulation(state.simulation_id)

    updated_model_quantities =
      case simulation do
        nil -> model_quantities
        sim -> sim.model_quantities || model_quantities
      end

    new_state = %{
      state
      | model_quantities: updated_model_quantities,
        last_updated: DateTime.utc_now()
    }

    Phoenix.PubSub.broadcast(
      AppBackend.PubSub,
      "simulation_state:#{state.simulation_id}",
      {:state_updated, new_state}
    )

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:remove_devices_and_renumber, device_ids_to_remove}, state) do
    # Convert all device IDs to strings for consistency (they should already be strings, but ensure)
    device_ids_str = Enum.map(device_ids_to_remove, &to_string/1)

    Logger.info("[SimulationState] Removing devices: #{inspect(device_ids_str)} from #{map_size(state.device_value_map)} devices")

    # Remove the selected devices from the map
    updated_map =
      Enum.reduce(device_ids_str, state.device_value_map, fn device_id, acc ->
        if Map.has_key?(acc, device_id) do
          Map.delete(acc, device_id)
        else
          Logger.warning("[SimulationState] Device ID #{device_id} not found in map")
          acc
        end
      end)

    Logger.info("[SimulationState] After removal: #{map_size(updated_map)} devices remaining")

    # Get remaining devices sorted by their current ID (as integer)
    remaining_devices =
      updated_map
      |> Map.values()
      |> Enum.sort_by(&safe_string_to_integer(&1["id"]))

    # Renumber devices sequentially starting from 1
    # If no devices remaining, create empty state
    {renumbered_devices, renumbered_map, new_count} =
      if length(remaining_devices) == 0 do
        {[], %{}, 0}
      else
        renumbered_devices =
          remaining_devices
          |> Enum.with_index(1)
          |> Enum.map(fn {device, new_index} ->
            device_id = to_string(new_index)

            # Update device ID and preserve other attributes
            device
            |> Map.put("id", device_id)
            |> Map.put("selected", false) # Clear selection after removal
          end)

        # Rebuild the device map with new IDs
        renumbered_map =
          renumbered_devices
          |> Enum.map(&{&1["id"], &1})
          |> Enum.into(%{})

        {renumbered_devices, renumbered_map, length(renumbered_devices)}
      end

    Logger.info("[SimulationState] Final count: #{new_count} devices")

    new_state = %{
      state
      | device_count: new_count,
        device_value_map: renumbered_map,
        device_value_list: renumbered_devices,
        last_updated: DateTime.utc_now()
    }

    Phoenix.PubSub.broadcast(
      AppBackend.PubSub,
      "simulation_state:#{state.simulation_id}",
      {:state_updated, new_state}
    )

    {:noreply, new_state}
  end

  # Handle device updates from MQTT (via PubSub)
  @impl true
  def handle_info({:device_value_append, entry}, state) do
    device_id = to_string(entry["id"] || entry[:id])

    Logger.debug("[SimulationState] Received device update for device #{device_id}")

    updated_device =
      Map.merge(
        Map.get(state.device_value_map, device_id, %{"id" => device_id}),
        entry
        |> Enum.map(fn {k, v} -> {to_string(k), v} end)
        |> Enum.into(%{})
        # Ensure ID is always a string
        |> Map.put("id", device_id)
        |> Map.put("last_updated", DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M:%S"))
        |> Map.put(
          "selected",
          Map.get(state.device_value_map, device_id, %{}) |> Map.get("selected", false)
        )
      )

    updated_map = Map.put(state.device_value_map, device_id, updated_device)
    updated_list = Map.values(updated_map) |> Enum.sort_by(&safe_string_to_integer(&1["id"]))

    new_state = %{
      state
      | device_value_map: updated_map,
        device_value_list: updated_list,
        last_updated: DateTime.utc_now()
    }

    Phoenix.PubSub.broadcast(
      AppBackend.PubSub,
      "simulation_state:#{state.simulation_id}",
      # Just broadcast the updated device
      {:device_updated, device_id, updated_device}
    )

    {:noreply, new_state}
  end

  # Handle device count updates from MQTT
  @impl true
  def handle_info({:device_count_updated, sim_id, count}, state) do
    if to_string(sim_id) == to_string(state.simulation_id) do
      Logger.info("[SimulationState] Device count updated to #{count}")
      handle_cast({:update_device_count, count, nil}, state)
    else
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private helpers

  defp normalize_simulation_id(simulation_id) when is_binary(simulation_id) do
    String.to_integer(simulation_id)
  end

  defp normalize_simulation_id(simulation_id) when is_integer(simulation_id) do
    simulation_id
  end

  defp safe_string_to_integer(id) when is_integer(id), do: id
  defp safe_string_to_integer(id) when is_binary(id), do: String.to_integer(id)

  defp via_tuple(simulation_id) do
    {:via, Registry, {SimulationRegistry, simulation_id}}
  end

  # Device data generation helpers
  defp generate_location(n) do
    locations = [
      "Office Floor 1",
      "Office Floor 2",
      "Conference Room A",
      "Server Room",
      "Building A - Floor 1",
      "Building A - Floor 2",
      "Building B - Lab 101",
      "Outdoor - Parking Lot"
    ]
    Enum.at(locations, rem(n - 1, length(locations)))
  end

  defp generate_status(n) do
    case rem(n, 2) do
      0 -> "🌐 Online"
      _ -> "🔴 Offline"
    end
  end

  defp generate_battery(n) do
    "#{rem(n, 100)}%"
  end

  defp generate_frequency(n) do
    "#{50 + rem(n, 30)}Hz"
  end

  defp generate_device_type(n) do
    case rem(n, 2) do
      0 -> "hvac_fan_001"
      _ -> "air_sensor_001"
    end
  end

  # Get device type for a specific device index based on model_quantities
  # Example: model_quantities = %{"hvac_fan_001" => 2, "air_sensor_001" => 3}
  # Device 1-2 will be "hvac_fan_001", Device 3-5 will be "air_sensor_001"
  defp get_device_type_for_index(device_index, model_quantities) when map_size(model_quantities) == 0 do
    # Fallback to old logic if no model_quantities
    generate_device_type(device_index)
  end

  defp get_device_type_for_index(device_index, model_quantities) do
    # Build a list of device types with their ranges
    # [{"hvac_fan_001", 1, 2}, {"air_sensor_001", 3, 5}]
    type_ranges =
      model_quantities
      |> Enum.reduce({[], 1}, fn {device_type, count}, {ranges, start_index} ->
        end_index = start_index + count - 1
        new_ranges = ranges ++ [{device_type, start_index, end_index}]
        {new_ranges, end_index + 1}
      end)
      |> elem(0)

    # Find which type range this device index falls into
    case Enum.find(type_ranges, fn {_type, start, ending} ->
           device_index >= start and device_index <= ending
         end) do
      {device_type, _, _} -> device_type
      nil ->
        # If device index is beyond all ranges, use fallback
        generate_device_type(device_index)
    end
  end

  defp generate_value(n) do
    "#{20 + rem(n, 60)}"
  end

  defp build_type_sequence(nil), do: []
  defp build_type_sequence(add_quantities) when map_size(add_quantities) == 0, do: []

  defp build_type_sequence(add_quantities) do
    add_quantities
    |> Enum.flat_map(fn {device_type, count} ->
      List.duplicate(device_type, count)
    end)
  end
end
