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
    GenServer.cast(via_tuple(sim_id), {:update_device_count, count})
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

    # Initialize devices with proper data
    device_value_list =
      1..device_count
      |> Enum.map(fn n ->
        %{
          "id" => to_string(n),
          "location" => generate_location(n),
          "status" => generate_status(n),
          "battery" => generate_battery(n),
          "frequency" => generate_frequency(n),
          "type" => generate_device_type(n),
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
  def handle_cast({:update_device_count, count}, state) do
    # When device count changes, recreate the device list
    device_value_list =
      1..count
      |> Enum.map(fn n ->
        device_id = to_string(n)
        # Keep existing device data if it exists, otherwise generate new data
        Map.get(state.device_value_map, device_id, %{
          "id" => device_id,
          "location" => generate_location(n),
          "status" => generate_status(n),
          "battery" => generate_battery(n),
          "frequency" => generate_frequency(n),
          "type" => generate_device_type(n),
          "value" => generate_value(n),
          "last_updated" => DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M:%S"),
          "selected" => false
        })
      end)

    device_value_map =
      device_value_list
      |> Enum.map(&{&1["id"], &1})
      |> Enum.into(%{})

    new_state = %{
      state
      | device_count: count,
        device_value_map: device_value_map,
        device_value_list: device_value_list,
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
      handle_cast({:update_device_count, count}, state)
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

  defp generate_value(n) do
    "#{20 + rem(n, 60)}"
  end
end
