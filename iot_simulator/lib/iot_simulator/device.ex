defmodule IotSimulator.Device do
  @moduledoc """
  Represents a single IoT device process
  Periodically publishes random sensor data to an MQTT topic
  """

  use GenServer
  require Logger

  alias IotSimulator.MQTT.DeviceAttributes
  alias IotSimulator.MQTT.{Publisher, TopicManager}

  @min_interval 10_000
  @max_interval 30_000

  @doc """
  Starts the GenServer with device_info (Ellie's approach)
  """
  def start_link(device_info) do
    device_id = Map.get(device_info, :id) || Map.get(device_info, "id")
    GenServer.start_link(__MODULE__, device_info, name: via_tuple(device_id))
  end

  # Initializes the device state, publishes metadata once, and schedules the first data send
  @impl true
  def init(device_info) do
    # frequency is stored as integer (seconds) in device_info
    # device_info comes from DeviceManager with atom keys
    frequency_seconds =
      case Map.get(device_info, :frequency) do
        freq when is_integer(freq) and freq > 0 -> freq
        _ ->
          Logger.warning("[Device #{Map.get(device_info, :id)}] Invalid or missing frequency in device_info: #{inspect(Map.get(device_info, :frequency))}, using default 30s")
          30
      end

    frequency_ms = frequency_seconds * 1000  # Convert seconds to milliseconds

    device_id = Map.get(device_info, :id)
    device_type = Map.get(device_info, :device_type)

    Logger.info("[Device #{device_id}] Initializing with frequency: #{frequency_seconds}s (#{frequency_ms}ms), type: #{inspect(device_type)}")

    # Ensure frequency is stored as integer (atom key) in metadata
    # device_info already has atom keys from DeviceManager
    device_info_with_int_frequency = Map.put(device_info, :frequency, frequency_seconds)

    # Publish device metadata ONCE when device starts - this populates all columns immediately
    # This includes all static metadata: location, status, battery, frequency, device_type, unit
    publish_metadata(device_id, device_info)

    # Schedule first value send at the correct frequency (don't send immediately)
    schedule_send(frequency_ms)
    Logger.info("[Device #{device_id}] Scheduled first value send in #{frequency_ms}ms (#{frequency_seconds}s)")
    {:ok, %{id: device_id, metadata: device_info_with_int_frequency, metadata_sent: true}}
  end

  # Returns a tuple for registering the device process via the Registry
  defp via_tuple(id), do: {:via, Registry, {IotSimulator.DeviceRegistry, id}}

  # Schedules the next data send after the specified interval
  defp schedule_send(interval_ms) do
    Process.send_after(self(), :send_data, interval_ms)
  end

  # Handles the :send_data message by publishing ONLY value to the MQTT topic
  # Reschedules the next send after publishing
  @impl true
  def handle_info(:send_data, state) do
    value = :rand.uniform(100)

    # Get frequency from metadata - it's stored as an integer (seconds)
    # Access with Map.get to handle both atom and string keys
    # Convert to milliseconds for scheduling
    # Ensure we have a valid integer frequency
    raw_frequency = Map.get(state.metadata, :frequency) || Map.get(state.metadata, "frequency")

    frequency_seconds =
      case raw_frequency do
        freq when is_integer(freq) and freq > 0 ->
          freq
        _ ->
          Logger.warning("[Device #{state.id}] Invalid frequency in metadata: #{inspect(raw_frequency)}, metadata keys: #{inspect(Map.keys(state.metadata))}, using default 30s")
          30
      end

    frequency_ms = frequency_seconds * 1000

    Logger.info("[Device #{state.id}] Publishing value: #{value}, frequency: #{frequency_seconds}s (#{frequency_ms}ms), next send in #{frequency_ms}ms")

    # Only send VALUE - metadata should already be set from initial publish
    payload =
      Jason.encode!(%{
        id: state.id,
        value: value
      })

    # Use sim_id from device_info metadata to publish to correct topic
    # Access with Map.get to handle both atom and string keys
    sim_id = Map.get(state.metadata, :sim_id) || Map.get(state.metadata, "sim_id") || System.get_env("SIMULATION_ID") || "unknown_simulation"
    data_topic = "iot/devices/#{sim_id}"

    ## Publish ONLY the value to the MQTT topic
    Publisher.publish(
      data_topic,
      payload
    )

    ## Reschedule the next data send at the correct frequency
    schedule_send(frequency_ms)

    # Ensure state metadata still has correct frequency (preserve it)
    updated_state = %{state | metadata: Map.put(state.metadata, :frequency, frequency_seconds)}

    {:noreply, updated_state}
  end

  # Publishes device metadata once when device initializes
  # Note: Does NOT include value field - value will be empty initially
  defp publish_metadata(id, device_info) do
    # Format frequency using DeviceAttributes
    # device_info uses atom keys from DeviceManager
    frequency_seconds = Map.get(device_info, :frequency) || 30
    frequency_str = DeviceAttributes.format_frequency(frequency_seconds)

    # Format battery as string with % if it's an integer
    battery_str =
      case Map.get(device_info, :battery) do
        battery when is_integer(battery) -> "#{battery}%"
        battery when is_binary(battery) -> battery
        _ -> ""
      end

    # Get unit based on device_type
    device_type = Map.get(device_info, :device_type) || ""
    unit = get_unit_for_device_type(device_type)

    payload =
      Jason.encode!(%{
        event: "device_initialized",
        sim_id: Map.get(device_info, :sim_id) || "",
        id: id,
        device_type: device_type,
        location: Map.get(device_info, :location) || "",
        status: Map.get(device_info, :status) || "🌐 Online",
        battery: battery_str,
        frequency: frequency_str,
        unit: unit,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      })

    # Publish to metadata topic: simulations/{sim_id}/devices/{device_id}/metadata
    sim_id = Map.get(device_info, :sim_id) || System.get_env("SIMULATION_ID") || "unknown_simulation"
    metadata_topic = TopicManager.device_metadata_topic(sim_id, id)

    Publisher.publish(
      metadata_topic,
      payload
    )

    Logger.info("[Device #{id}] Published metadata to #{metadata_topic}: #{payload}")
  end


  # Maps device_type to unit string
  defp get_unit_for_device_type("hvac_fan_001"), do: "°C"
  defp get_unit_for_device_type("hvac_fan"), do: "°C"
  defp get_unit_for_device_type("air_sensor_001"), do: "ppm"
  defp get_unit_for_device_type("air_sensor"), do: "ppm"
  defp get_unit_for_device_type(_), do: "units"

  @doc """
  Returns the number of registered devices in the registry
  """
  def count_running_devices do
    Registry.count(IotSimulator.DeviceRegistry)
  end
end
