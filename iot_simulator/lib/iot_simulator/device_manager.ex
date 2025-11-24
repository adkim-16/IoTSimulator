defmodule IotSimulator.DeviceManager do
  @moduledoc """
  Manages IoT devices dynamically - can add/remove devices at runtime
  This will be controlled via MQTT messages from the Phoenix backend
  """

  use GenServer
  require Logger

  alias IotSimulator.Device
  alias IotSimulator.MQTT.DeviceAttributes

  @doc """
  Starts the DeviceManager GenServer
  """
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  # Initializes the DeviceManager state
  @impl true
  def init(_) do
    # Store sim_id from environment at initialization
    # DeviceManager is per-simulation, so sim_id is constant for this instance
    sim_id = System.get_env("SIMULATION_ID") || "unknown_simulation"

    Logger.info("[DeviceManager] Initializing for simulation: #{sim_id}")

    # Start with 0 devices, let MQTT control the count
    {:ok,
     %{
       sim_id: sim_id,
       device_count: 0,
       next_device_id: 1,
       devices: %{}
     }}
  end

  @doc """
  Set total number of devices (removes all and adds new ones).

  - `device_types` is an ordered list specifying the device type for each device.
  - `device_frequencies` is an ordered list specifying the emit frequency (in seconds) for each device.

  If frequencies are not provided for some devices, a random frequency will be generated.
  """
  def set_device_count(count, device_types \\ nil, device_frequencies \\ nil) when count >= 0 do
    GenServer.call(__MODULE__, {:set_device_count, count, device_types, device_frequencies})
  end

  @doc """
  Get current device count
  """
  def device_count do
    GenServer.call(__MODULE__, :device_count)
  end

  @doc """
  Get device status information
  """
  def device_status do
    GenServer.call(__MODULE__, :device_status)
  end

  # Handles setting device count, starting/stopping devices as needed
  @impl true
  def handle_call({:set_device_count, count, device_types, device_frequencies}, _from, state) do
    current_count = state.device_count
    existing_devices = state.devices

    cond do
      # Adding devices: Only start NEW devices, preserve existing ones
      count > current_count ->
        Logger.info("[DeviceManager] Adding #{count - current_count} new devices (total: #{count}). Preserving #{current_count} existing devices.")

        # Extract device_types for NEW devices only (skip existing ones)
        # device_types list from Phoenix contains ALL devices, so we need to slice it starting from current_count
        new_device_types =
          if device_types && length(device_types) > current_count do
            # Take only the device_types for NEW devices (starting from index current_count)
            Enum.slice(device_types, current_count, count - current_count)
          else
            nil
          end

        # Extract device_frequencies for NEW devices only (skip existing ones)
        # device_frequencies list from Phoenix contains ALL devices, aligned with device_types
        new_device_frequencies =
          if device_frequencies && length(device_frequencies) > current_count do
            Enum.slice(device_frequencies, current_count, count - current_count)
          else
            nil
          end

        # Start only NEW devices (from current_count + 1 to count)
        # Pass existing_devices to preserve them
        new_devices =
          start_devices(
            current_count + 1,
            count,
            existing_devices,
            state,
            new_device_types,
            new_device_frequencies
          )

        new_state = %{
          state
          | device_count: count,
            next_device_id: count + 1,
            devices: new_devices
        }

        Logger.info("[DeviceManager] Added #{count - current_count} new devices. Total devices: #{count}")
        {:reply, :ok, new_state}

      # Removing devices: Stop devices above the new count
      count < current_count ->
        Logger.info("[DeviceManager] Removing #{current_count - count} devices (total: #{count})")

        # Stop devices with IDs > count
        devices_to_remove =
          existing_devices
          |> Enum.filter(fn {id, _} -> id > count end)

        Enum.each(devices_to_remove, fn {_id, {pid, _info}} ->
          GenServer.stop(pid)
        end)

        # Keep only devices with IDs <= count
        remaining_devices =
          existing_devices
          |> Enum.filter(fn {id, _} -> id <= count end)
          |> Enum.into(%{})

        new_state = %{
          state
          | device_count: count,
            next_device_id: count + 1,
            devices: remaining_devices
        }

        Logger.info("[DeviceManager] Removed #{current_count - count} devices. Remaining devices: #{count}")
        {:reply, :ok, new_state}

      # Count unchanged: Do nothing, preserve existing devices
      count == current_count ->
        Logger.info("[DeviceManager] Device count unchanged: #{count}. No devices to add/remove.")
        {:reply, :ok, state}

      # Setting count to 0: Stop all devices
      count == 0 ->
        Logger.info("[DeviceManager] Stopping all devices")
        Enum.each(existing_devices, fn {_id, {pid, _info}} ->
          GenServer.stop(pid)
        end)

        new_state = %{
          state
          | device_count: 0,
            next_device_id: 1,
            devices: %{}
        }

        {:reply, :ok, new_state}
    end
  end

  # Backward compatibility: handle call without device_types
  @impl true
  def handle_call({:set_device_count, count}, _from, state) do
    handle_call({:set_device_count, count, nil, nil}, nil, state)
  end

  # Handles retrieving current device count
  @impl true
  def handle_call(:device_count, _from, state) do
    {:reply, state.device_count, state}
  end

  # Handles retrieving device status information
  @impl true
  def handle_call(:device_status, _from, state) do
    device_info =
      Enum.map(state.devices, fn {id, {_pid, info}} ->
        %{
          sim_id: state.sim_id,
          id: id,
          status: "online",
          last_seen: info.last_seen,
          device_type: info.device_type,
          location: info.location,
          battery: info.battery,
          frequency: info.frequency
        }
      end)

    {:reply, device_info, state}
  end

  # Starts devices with IDs from start_id to end_id, preserving existing devices
  # IoT Simulator generates ALL metadata itself - no fallbacks to Phoenix
  # device_types is a list of device types for NEW devices only (e.g., ["air_sensor_001", "hvac_fan_001", ...])
  # device_frequencies is a list of emit frequencies (in seconds) for NEW devices only
  # existing_devices are preserved and not restarted
  defp start_devices(
         start_id,
         end_id,
         existing_devices \\ %{},
         state \\ %{},
         device_types \\ [],
         device_frequencies \\ []
       )
       when start_id <= end_id do
    Enum.reduce(start_id..end_id, existing_devices, fn id, acc ->
      # Check if device already exists - if so, preserve it (don't restart)
      if Map.has_key?(acc, id) do
        Logger.debug("[DeviceManager] Device #{id} already exists, preserving it")
        acc
      else
        # Get device_type from device_types list in order (based on NEW device index)
        # For NEW devices: start_id -> device_types[0], start_id+1 -> device_types[1], etc.
        device_type_index = id - start_id

        device_type =
          if device_types && length(device_types) > device_type_index do
            Enum.at(device_types, device_type_index)
          else
            # Generate random device type if list is not provided or index is out of bounds
            DeviceAttributes.generate_device_type()
          end

        # Get frequency from device_frequencies list (seconds) if provided, otherwise generate randomly
        frequency_seconds =
          if device_frequencies && length(device_frequencies) > device_type_index do
            case Enum.at(device_frequencies, device_type_index) do
              freq when is_integer(freq) and freq > 0 ->
                freq

              other ->
                Logger.warning(
                  "[DeviceManager] Invalid frequency #{inspect(other)} for device #{id}, falling back to random"
                )

                DeviceAttributes.generate_frequency()
            end
          else
            DeviceAttributes.generate_frequency()
          end

      # IoT Simulator generates ALL metadata itself - NO fallbacks to Phoenix
      location = DeviceAttributes.generate_location()
      status = DeviceAttributes.generate_status()
      battery_percent = DeviceAttributes.generate_battery()

      # Build device_info for Device.start_link
      # Use sim_id from state (set at init) - consistent across all devices
      device_info = %{
        sim_id: state.sim_id,
        id: id,
        last_seen: DateTime.utc_now(),
        device_type: device_type,
        location: location,
        status: status,
        battery: battery_percent,  # Device expects integer
        frequency: frequency_seconds
      }

      Logger.info("[DeviceManager] Starting device #{id} with type: #{device_type}, location: #{location}, battery: #{battery_percent}%, frequency: #{frequency_seconds}s")

      case Device.start_link(device_info) do
        {:ok, pid} ->
          Logger.info("[DeviceManager] Successfully started device #{id}")
          # Store device info for status queries - keep structure consistent with device_info
          stored_info = %{
            sim_id: state.sim_id,
            last_seen: DateTime.utc_now(),
            device_type: device_type,
            location: location,
            battery: battery_percent,
            frequency: frequency_seconds
          }

          Map.put(acc, id, {pid, stored_info})

        {:error, reason} ->
          Logger.error("[DeviceManager] Failed to start device #{id}: #{inspect(reason)}")
          acc
      end
      end
    end)
  end

  # Base case for starting devices when start_id > end_id
  # Keep arity 6 to match the main start_devices/6 definition (with defaults)
  defp start_devices(_, _, existing_devices, _state, _device_types, _device_frequencies),
    do: existing_devices
end
