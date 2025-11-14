defmodule AppBackend.Simulations.SimulationState do
  use GenServer
  require Logger

  alias AppBackend.Repo
  alias AppBackend.Devices.DeviceModel
  alias AppBackend.Simulations
  alias AppBackend.Simulations.{Simulation, SimulationRegistry}
  alias AppBackend.MQTT.Publisher

  @moduledoc """
  Manages persistent state for a single simulation.
  One GenServer per running simulation.
  """

  @default_device_profiles %{
    "hvac_fan_001" => %{
      frequency_range: 10..60,
      unit: "units",
      battery_range: 1..100
    },
    "air_sensor_001" => %{
      frequency_range: 10..60,
      unit: "units",
      battery_range: 1..100
    }
  }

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

    device_models = load_device_models()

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
        device_type = get_device_type_for_index(n, model_quantities)
        build_metadata_device(n, device_type, device_models)
      end)

    device_value_map =
      device_value_list
      |> Enum.map(&{&1["id"], &1})
      |> Enum.into(%{})

    # Send device metadata and device count to IoT simulator via MQTT
    # set_device_count will automatically send metadata if provided
    if device_count > 0 do
      Publisher.set_device_count(simulation_id, device_count, device_value_list)
      Logger.info("[SimulationState] Sent metadata and device count (#{device_count}) to IoT simulator")
    end

    state = %{
      simulation_id: simulation_id,
      device_count: device_count,
      device_status: %{},
      device_value_map: device_value_map,
      device_value_list: device_value_list,
      model_quantities: model_quantities,
      device_models: device_models,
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
    updated_map =
      Enum.reduce(devices, state.device_value_map, fn device, acc ->
        device_id = to_string(device["id"])

        mapped_device =
          device
          |> Map.put("id", device_id)
          |> Map.put("selected", false)
          |> Map.put("last_updated", Calendar.strftime(DateTime.utc_now(), "%Y-%m-%d %H:%M:%S"))

        Map.put(acc, device_id, mapped_device)
      end)

    updated_list =
      updated_map
      |> Map.values()
      |> Enum.sort_by(&safe_string_to_integer(&1["id"]))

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

      device_models = state.device_models || load_device_models()

      new_devices =
        Enum.with_index(new_device_ids, fn n, idx ->
          device_type =
            if length(type_sequence) > 0 do
              Enum.at(type_sequence, idx) || generate_device_type(n)
            else
              get_device_type_for_index(n, state.model_quantities || %{})
            end

          build_metadata_device(n, device_type, device_models)
        end)

      updated_map =
        Enum.reduce(new_devices, state.device_value_map, fn device, acc ->
          Map.put(acc, device["id"], device)
        end)

      updated_list =
        updated_map
        |> Map.values()
        |> Enum.sort_by(&safe_string_to_integer(&1["id"]))

      updated_model_quantities = merge_model_quantities(model_quantities, add_quantities)

      # Send metadata for new devices to IoT simulator via MQTT
      Publisher.send_devices_metadata(state.simulation_id, new_devices)
      Logger.info("[SimulationState] Sent metadata for #{length(new_devices)} new devices to IoT simulator")

      new_state = %{
        state
        | device_count: count,
          device_value_map: updated_map,
          device_value_list: updated_list,
          model_quantities: updated_model_quantities,
          device_models: device_models,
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

    # Cancel existing timers since IDs will change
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

    # Notify IoT simulator of the new device count
    Publisher.set_device_count(state.simulation_id, new_count)

    # If devices were renumbered, preserve their metadata (already done in renumbered_devices)
    if new_count > 0 do
      # Metadata (status, battery, frequency) is already preserved in renumbered_devices
      # Just need to send updated IDs to IoT simulator
      Publisher.send_devices_metadata(state.simulation_id, renumbered_devices)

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
    else
      # All devices removed - clear everything
      new_state = %{
        state
        | device_count: 0,
          device_value_map: %{},
          device_value_list: [],
          last_updated: DateTime.utc_now()
      }

      Phoenix.PubSub.broadcast(
        AppBackend.PubSub,
        "simulation_state:#{state.simulation_id}",
        {:state_updated, new_state}
      )

      {:noreply, new_state}
    end
  end

  # Handle device updates from MQTT (via PubSub)
  @impl true
  def handle_info({:device_value_append, entry}, state) do
    device_id = to_string(entry["id"] || entry[:id])

    Logger.debug("[SimulationState] Received device update for device #{device_id}")

    existing_device = Map.get(state.device_value_map, device_id, %{"id" => device_id})

    # Check if this is a metadata event or a value-only update
    entry_str = Enum.map(entry, fn {k, v} -> {to_string(k), v} end) |> Enum.into(%{})

    is_metadata_event = entry_str["event"] == "device_metadata"

    # Metadata fields (status, battery, frequency, location) are HARDCODED - never change after initial set
    # Only VALUE field should change during simulation
    updated_device =
      if is_metadata_event do
        # Metadata event from IoT simulator: IGNORE it - we already have hardcoded values
        # This prevents IoT simulator from overwriting our hardcoded metadata
        # Only update timestamp, keep all existing metadata fields unchanged
        existing_device
        |> Map.put("id", device_id)
        |> Map.put("last_updated", DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M:%S"))
        |> Map.put("selected", Map.get(existing_device, "selected", false))
        # DO NOT merge entry_str - ignore metadata from IoT simulator
      else
        # Value-only update: ONLY update value field - preserve ALL metadata fields exactly as they are
        value = if entry_str["value"] || entry_str[:value], do: to_string(entry_str["value"] || entry_str[:value]), else: Map.get(existing_device, "value", "")

        # DO NOT touch any metadata fields (status, battery, frequency, location, type) - only update value and timestamp
        existing_device
        |> Map.put("value", value)
        |> Map.put("id", device_id)
        |> Map.put("last_updated", DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M:%S"))
        # Keep ALL other fields exactly as they are - never change status, battery, frequency
      end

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

  defp generate_status do
    # Randomly generate status - will be hardcoded and never change
    Enum.random([
      "🌐 Online",
      "🔴 Offline"
    ])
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

  defp merge_model_quantities(model_quantities, nil), do: model_quantities || %{}

  defp merge_model_quantities(model_quantities, add_quantities) do
    Enum.reduce(add_quantities, model_quantities || %{}, fn {device_type, qty}, acc ->
      Map.update(acc, device_type, qty, &(&1 + qty))
    end)
  end

  defp build_type_sequence(nil), do: []
  defp build_type_sequence(add_quantities) when map_size(add_quantities) == 0, do: []

  defp build_type_sequence(add_quantities) do
    add_quantities
    |> Enum.flat_map(fn {device_type, count} ->
      List.duplicate(device_type, count)
    end)
  end

  # Fixed frequency options: 5s, 10s, 30s, 1m (60s), 5m (300s)
  @frequency_options [5, 10, 30, 60, 300]

  defp build_metadata_device(id, device_type, device_models) do
    profile = Map.get(device_models, device_type, default_profile(device_type))

    # Generate initial random values immediately
    # Battery: from DeviceModel range
    # Frequency: from fixed options (5s, 10s, 30s, 1m, 5m)
    battery_range = Map.get(profile, :battery_range, 1..100)

    # Generate random battery from range and frequency from fixed options
    battery_percent = Enum.random(battery_range)
    frequency_seconds = Enum.random(@frequency_options)

    # Format frequency
    frequency_str = format_frequency_display(frequency_seconds)
    battery_str = "#{battery_percent}%"

    # Build device metadata with initial values populated immediately
    %{
      "id" => to_string(id),
      "location" => generate_location(id),
      "status" => generate_status(),
      "battery" => battery_str,  # Generated immediately, never changes
      "frequency" => frequency_str,  # Generated immediately, never changes
      "type" => format_type_label(device_type),
      "device_type" => device_type,
      "value" => "",
      "unit" => profile[:unit] || "units",
      "battery_range" => range_to_map(battery_range),
      "last_updated" => Calendar.strftime(DateTime.utc_now(), "%Y-%m-%d %H:%M:%S"),
      "selected" => false
    }
  end

  # Helper to format frequency for display
  defp format_frequency_display(seconds) when seconds == 300 do
    "every 5 min"
  end
  defp format_frequency_display(seconds) when seconds == 60 do
    "every 1 min"
  end
  defp format_frequency_display(seconds) when is_integer(seconds) do
    "every #{seconds}s"
  end
  defp format_frequency_display(_), do: "every 30s"

  # Helper to convert Range to map for JSON serialization
  defp range_to_map(%Range{first: first, last: last}) do
    %{"min" => first, "max" => last}
  end
  defp range_to_map(first..last) when is_integer(first) and is_integer(last) do
    %{"min" => first, "max" => last}
  end
  defp range_to_map(_), do: %{"min" => 10, "max" => 60}

  defp build_frequency_range(min_val, max_val) do
    min_c = trunc(min_val) |> max(10) |> min(60)
    max_c = trunc(max_val) |> max(10) |> min(60)

    if min_c > max_c do
      min_c..min_c
    else
      min_c..max_c
    end
  end

  defp load_device_models do
    DeviceModel
    |> Repo.all()
    |> Enum.reduce(@default_device_profiles, fn model, acc ->
      Map.put(acc, model.model_key, profile_from_model(model, acc))
    end)
  rescue
    _ ->
      @default_device_profiles
  end

  defp profile_from_model(%DeviceModel{} = model, acc) do
    fallback = Map.get(acc, model.model_key, %{frequency: nil, unit: "units", battery_range: 1..100})
    capabilities = model.capabilities || %{}

    frequency =
      cond do
        is_integer(model.default_frequency) and model.default_frequency > 0 ->
          model.default_frequency

        true ->
          fallback[:frequency]
      end

    frequency_range =
      case capabilities["frequency_range"] do
        %{"min" => min, "max" => max}
        when is_number(min) and is_number(max) and trunc(max) > trunc(min) ->
          build_frequency_range(trunc(min), trunc(max))

        _ ->
          # Always use fallback range (10..60) for uniform distribution
          # Don't use jitter calculation as it creates narrow ranges
          fallback[:frequency_range] || 10..60
      end

    unit =
      case capabilities["unit"] do
        unit when is_binary(unit) and unit != "" -> unit
        _ -> fallback[:unit] || "units"
      end

    battery_range =
      case capabilities["battery_range"] do
        %{"min" => min, "max" => max}
        when is_number(min) and is_number(max) and trunc(max) > trunc(min) ->
          trunc(min)..trunc(max)

        _ ->
          fallback[:battery_range] || 1..100
      end

    %{
      frequency: frequency,
      frequency_range: frequency_range,
      unit: unit,
      battery_range: battery_range
    }
  end

  defp default_profile(device_type) do
    Map.get(@default_device_profiles, device_type, %{frequency_range: 10..60, unit: "units", battery_range: 1..100})
  end

  defp format_type_label(nil), do: "unknown"

  defp format_type_label(device_type) do
    device_type
    |> String.split("_")
    |> Enum.take(2)
    |> Enum.join("_")
  end
end
