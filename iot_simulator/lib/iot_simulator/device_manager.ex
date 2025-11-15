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
    # Start with 0 devices, let MQTT control the count
    {:ok,
     %{
       device_count: 0,
       next_device_id: 1,
       devices: %{},
       device_metadata: %{}  # Store device metadata received from Phoenix
     }}
  end

  @doc """
  Set total number of devices (removes all and adds new ones)
  """
  def set_device_count(count) when count >= 0 do
    GenServer.call(__MODULE__, {:set_device_count, count})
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

  @doc """
  Store device metadata received from Phoenix backend
  """
  def set_device_metadata(device_id, metadata) do
    GenServer.cast(__MODULE__, {:set_device_metadata, device_id, metadata})
  end

  # Handles setting device count, starting/stopping devices as needed
  @impl true
  def handle_call({:set_device_count, count}, _from, state) do
    # Remove all existing devices
    Enum.each(state.devices, fn {_id, {pid, _info}} ->
      GenServer.stop(pid)
    end)

    # Start new devices with stored metadata
    new_devices =
      if count > 0 do
        start_devices(1, count, %{}, state.device_metadata || %{})
      else
        %{}
      end

    new_state = %{
      state
      | device_count: count,
        next_device_id: count + 1,
        devices: new_devices
    }

    Logger.info("Set device count to #{count}")
    {:reply, :ok, new_state}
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
          id: id,
          status: "online",
          last_seen: info.last_seen,
          device_type: info.device_type,
          location: info.location
        }
      end)

    {:reply, device_info, state}
  end

  # Handles storing device metadata
  @impl true
  def handle_cast({:set_device_metadata, device_id, metadata}, state) do
    device_id_str = to_string(device_id)
    updated_metadata = Map.put(state.device_metadata || %{}, device_id_str, metadata)

    new_state = %{state | device_metadata: updated_metadata}
    Logger.info("Stored metadata for device #{device_id_str}")

    {:noreply, new_state}
  end

  # Starts devices with IDs from start_id to end_id, preserving existing devices
  defp start_devices(start_id, end_id, existing_devices \\ %{}, device_metadata \\ %{}) when start_id <= end_id do
    Enum.reduce(start_id..end_id, existing_devices, fn id, acc ->
      device_id_str = to_string(id)
      metadata = Map.get(device_metadata, device_id_str)

      # Use metadata from Phoenix if available, otherwise generate randomly
      {location, status, battery_str, frequency_seconds} =
        if metadata do
          # Phoenix sends actual values - use them directly
          # Parse battery from "XX%" format if needed, otherwise use as-is
          battery_value =
            case metadata["battery"] do
              battery when is_binary(battery) ->
                # Extract number from "XX%" or use as-is
                String.replace(battery, "%", "")
              _ ->
                # Fallback: generate from range if Phoenix didn't send value
                to_string(DeviceAttributes.generate_battery(metadata["battery_range"]))
            end

          # Parse frequency from "every Xs" or "every X min" format
          frequency_value =
            case metadata["frequency"] do
              freq when is_binary(freq) ->
                # Parse frequency string to seconds (e.g., "every 30s" -> 30, "every 1 min" -> 60)
                parse_frequency_to_seconds(freq)
              _ ->
                # Fallback: generate from range if Phoenix didn't send value
                DeviceAttributes.generate_frequency(metadata["frequency_range"])
            end

          {
            metadata["location"] || DeviceAttributes.generate_location(),
            metadata["status"] || DeviceAttributes.generate_status(),
            "#{battery_value}%",
            frequency_value
          }
        else
          # No metadata from Phoenix - generate everything randomly
          battery = DeviceAttributes.generate_battery(nil)
          {
            DeviceAttributes.generate_location(),
            DeviceAttributes.generate_status(),
            "#{battery}%",
            DeviceAttributes.generate_frequency(nil)
          }
        end

      case Device.start_link(id, %{
        location: location,
        status: status,
        battery: battery_str,
        frequency: frequency_seconds,
        device_type: metadata && metadata["device_type"] || "sensor_node"
      }) do
        {:ok, pid} ->
          device_info = %{
            last_seen: DateTime.utc_now(),
            device_type: metadata && metadata["device_type"] || "sensor_node",
            location: location
          }

          Map.put(acc, id, {pid, device_info})

        {:error, reason} ->
          Logger.error("Failed to start device #{id}: #{inspect(reason)}")
          acc
      end
    end)
  end

  # Base case for starting devices when start_id > end_id
  defp start_devices(_, _, existing_devices, _), do: existing_devices

  # Helper to parse frequency string to seconds
  # Examples: "every 30s" -> 30, "every 1 min" -> 60, "every 5 min" -> 300
  defp parse_frequency_to_seconds(nil), do: 30
  defp parse_frequency_to_seconds("every 5 min"), do: 300
  defp parse_frequency_to_seconds("every 1 min"), do: 60
  defp parse_frequency_to_seconds(freq) when is_binary(freq) do
    # Try to match "every Xs" pattern
    case Regex.run(~r/every (\d+)s/, freq) do
      [_, seconds_str] ->
        case Integer.parse(seconds_str) do
          {seconds, _} -> seconds
          :error -> 30
        end
      _ -> 30  # Default fallback
    end
  end
  defp parse_frequency_to_seconds(seconds) when is_integer(seconds), do: seconds
  defp parse_frequency_to_seconds(_), do: 30
end
