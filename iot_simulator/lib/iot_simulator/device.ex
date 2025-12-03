defmodule IotSimulator.Device do
  @moduledoc """
  Represents a single IoT device process
  Periodically publishes random sensor data to an MQTT topic
  """

  use GenServer
  require Logger

  alias IotSimulator.MQTT.DeviceAttributes
  alias IotSimulator.MQTT.{Publisher, TopicManager}
  alias IotSimulator.Models.ModelConfigs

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

    # Retrieve simulation curve parameters based on device type
    config = ModelConfigs.get(device_type)

    # Give each device a unique phase offset for sine wave variation
    phase = :rand.uniform() * 2 * :math.pi

    # Ensure frequency is stored as integer (atom key) in metadata
    # device_info already h, as atom keys from DeviceManager
    device_info_with_int_frequency = Map.put(device_info, :frequency, frequency_seconds)

    # Publish device metadata ONCE when device starts - this populates all columns immediately
    # This includes all static metadata: location, status, battery, frequency, device_type, unit
    publish_metadata(device_id, device_info)

    # Only schedule value sends if device is online
    # Get status from device_info (can be atom or string key)
    device_status = Map.get(device_info, :status) || Map.get(device_info, "status") || "🌐 Online"
    is_online = device_status == "🌐 Online" || device_status == :"🌐 Online" || String.contains?(to_string(device_status), "Online")

    timer = if is_online do
      schedule_send(frequency_ms)
    else
      nil
    end

    if is_online do
      Logger.info("[Device #{device_id}] Scheduled first value send in #{frequency_ms}ms (#{frequency_seconds}s)")
    else
      Logger.info("[Device #{device_id}] Device is offline (#{device_status}) - not scheduling value sends")
    end

    # Store original metadata for reset functionality - preserve original random values
    original_metadata = %{
      :status => Map.get(device_info, :status),
      :location => Map.get(device_info, :location),
      :battery => Map.get(device_info, :battery),
      :frequency => frequency_seconds,
      :device_type => Map.get(device_info, :device_type),
      :sim_id => Map.get(device_info, :sim_id)
    }

    {:ok, %{id: device_id, metadata: device_info_with_int_frequency, original_metadata: original_metadata, metadata_sent: true, config: config, phase: phase, step: 0, frequency: frequency_seconds, send_timer: timer}}
  end

  # Returns a tuple for registering the device process via the Registry
  defp via_tuple(id), do: {:via, Registry, {IotSimulator.DeviceRegistry, id}}

  # Schedules the next data send after the specified interval
  # Returns the timer reference
  defp schedule_send(interval_ms) do
    Process.send_after(self(), :send_data, interval_ms)
  end

  # Handles the :send_data message by publishing ONLY value to the MQTT topic
  # Reschedules the next send after publishing
  # Only sends data if device is online
  @impl true
  def handle_info(:send_data, state) do
    # Check if device is online before sending data
    device_status = Map.get(state.metadata, :status) || Map.get(state.metadata, "status") || "🌐 Online"
    is_online = device_status == "🌐 Online" || device_status == :"🌐 Online" || String.contains?(to_string(device_status), "Online")

    if not is_online do
      Logger.info("[Device #{state.id}] Device is offline (#{device_status}) - skipping data send")
      # Don't reschedule if offline
      {:noreply, %{state | send_timer: nil}}
    else
      # Generate sensor value based on sine wave curve from ModelConfigs
      config = state.config || ModelConfigs.get("default")
      step = state.step || 0
      phase = state.phase || 0

      # Calculate sine wave value: offset + amplitude * sin(frequency * step + phase)
      sine_value = config.offset + config.amplitude * :math.sin(config.frequency * step + phase)

      # Add random noise for realism
      noise = (:rand.uniform() - 0.5) * config.noise_amplitude
      noised_value = sine_value + noise

      # Round to specified decimal places
      value = Float.round(noised_value, config.decimals)

      # Get frequency from state - it's stored directly in state as integer (seconds)
      # Fallback to metadata if not in state (for backward compatibility)
      frequency_seconds =
        cond do
          Map.has_key?(state, :frequency) && is_integer(state.frequency) && state.frequency > 0 ->
            state.frequency
          Map.has_key?(state, :metadata) ->
            raw_frequency = Map.get(state.metadata, :frequency) || Map.get(state.metadata, "frequency")
            case raw_frequency do
              freq when is_integer(freq) and freq > 0 -> freq
              _ ->
                Logger.warning("[Device #{state.id}] Invalid frequency in state/metadata: #{inspect(raw_frequency)}, using default 30s")
                30
            end
          true ->
            Logger.warning("[Device #{state.id}] No frequency found in state, using default 30s")
            30
        end

      frequency_ms = frequency_seconds * 1000

      Logger.info("[Device #{state.id}] Publishing value: #{value}, using frequency: #{frequency_seconds}s (#{frequency_ms}ms), scheduling next send in #{frequency_ms}ms")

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
      timer = schedule_send(frequency_ms)

      # Ensure state still has correct frequency (preserve it)
      # Increment step counter for next sine wave calculation
      # Preserve all state fields: config, phase, metadata_sent
      updated_metadata = Map.put(state.metadata, :frequency, frequency_seconds)
      updated_state = %{
        state
        | metadata: updated_metadata,
          frequency: frequency_seconds,  # Store frequency directly in state for reliable access
          step: step + 1,
          config: config,
          phase: phase,
          send_timer: timer
      }

      {:noreply, updated_state}
    end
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

    # Always use "units" for all devices
    device_type = Map.get(device_info, :device_type) || ""
    unit = "units"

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

  @doc """
  Control device status (on/off)
  """
  def set_status(device_id, status) when status in ["on", "off"] do
    case Registry.lookup(IotSimulator.DeviceRegistry, device_id) do
      [{pid, _}] ->
        GenServer.cast(pid, {:set_status, status})
        :ok
      [] ->
        {:error, :device_not_found}
    end
  end

  @doc """
  Update device frequency
  """
  def update_frequency(device_id, frequency_seconds) when is_integer(frequency_seconds) and frequency_seconds > 0 do
    case Registry.lookup(IotSimulator.DeviceRegistry, device_id) do
      [{pid, _}] ->
        GenServer.cast(pid, {:update_frequency, frequency_seconds})
        :ok
      [] ->
        {:error, :device_not_found}
    end
  end

  @doc """
  Reset device (turn off, set value to 0, reset frequency to 10s)
  """
  def reset_device(device_id) do
    case Registry.lookup(IotSimulator.DeviceRegistry, device_id) do
      [{pid, _}] ->
        GenServer.cast(pid, {:reset_device})
        :ok
      [] ->
        {:error, :device_not_found}
    end
  end

  # Handle status change (on/off)
  @impl true
  def handle_cast({:set_status, status}, state) do
    Logger.info("[Device #{state.id}] Setting status to: #{status}")

    # Update metadata with new status
    status_emoji = if status == "on", do: "🌐 Online", else: "🔴 Offline"
    updated_metadata = Map.put(state.metadata, :status, status_emoji)

    # If turning off, cancel scheduled sends
    new_state =
      if status == "off" do
        # Cancel any pending sends
        if state.send_timer do
          Process.cancel_timer(state.send_timer)
        end
        %{state | metadata: updated_metadata, send_timer: nil}
      else
        # If turning on and no timer exists, schedule a send
        timer =
          if is_nil(state.send_timer) do
            frequency_ms = state.frequency * 1000
            schedule_send(frequency_ms)
          else
            state.send_timer
          end
        %{state | metadata: updated_metadata, send_timer: timer}
      end

    # Publish updated metadata
    publish_metadata(state.id, updated_metadata)

    {:noreply, new_state}
  end

  # Handle frequency update
  @impl true
  def handle_cast({:update_frequency, frequency_seconds}, state) do
    Logger.info("[Device #{state.id}] Updating frequency to: #{frequency_seconds}s")

    frequency_ms = frequency_seconds * 1000

    # Cancel existing timer
    if state.send_timer do
      Process.cancel_timer(state.send_timer)
    end

    # Update metadata and state
    updated_metadata = Map.put(state.metadata, :frequency, frequency_seconds)

    # Schedule next send with new frequency (only if device is online)
    device_status = Map.get(state.metadata, :status) || Map.get(state.metadata, "status") || "🌐 Online"
    is_online = device_status == "🌐 Online" || device_status == :"🌐 Online" || String.contains?(to_string(device_status), "Online")

    timer =
      if is_online do
        schedule_send(frequency_ms)
      else
        nil
      end

    new_state = %{
      state
      | frequency: frequency_seconds,
        metadata: updated_metadata,
        send_timer: timer
    }

    # Publish updated metadata
    publish_metadata(state.id, updated_metadata)

    {:noreply, new_state}
  end

  # Handle device reset - restores original random values from initialization
  @impl true
  def handle_cast({:reset_device}, state) do
    Logger.info("[Device #{state.id}] Resetting device to original values")

    # Cancel any pending sends
    if state.send_timer do
      Process.cancel_timer(state.send_timer)
    end

    # Restore original metadata (location, status, battery, frequency)
    original_meta = state.original_metadata || state.metadata

    # Get original frequency or use current if original not available
    original_frequency = Map.get(original_meta, :frequency) || state.frequency || 30
    original_frequency_ms = original_frequency * 1000

    # Restore original values
    restored_metadata = %{
      state.metadata
      | :status => Map.get(original_meta, :status, "🌐 Online"),
        :location => Map.get(original_meta, :location, ""),
        :battery => Map.get(original_meta, :battery, 50),
        :frequency => original_frequency
    }

    # Generate a new random value immediately using step=0 (restart sine wave)
    config = state.config || ModelConfigs.get("default")
    phase = state.phase || 0
    step = 0  # Reset to beginning of sine wave

    # Calculate new value: offset + amplitude * sin(frequency * step + phase)
    sine_value = config.offset + config.amplitude * :math.sin(config.frequency * step + phase)

    # Add random noise for realism
    noise = (:rand.uniform() - 0.5) * config.noise_amplitude
    noised_value = sine_value + noise

    # Round to specified decimal places
    new_value = Float.round(noised_value, config.decimals)

    Logger.info("[Device #{state.id}] Reset: Generated new value #{new_value} (step=0, phase=#{phase})")

    # Publish the new value immediately
    sim_id = Map.get(state.metadata, :sim_id) || Map.get(state.metadata, "sim_id") || System.get_env("SIMULATION_ID") || "unknown_simulation"
    data_topic = "iot/devices/#{sim_id}"

    value_payload = Jason.encode!(%{
      id: state.id,
      value: new_value
    })

    # Only publish value if device is online
    original_status = Map.get(original_meta, :status) || Map.get(restored_metadata, :status) || "🌐 Online"
    is_online = original_status == "🌐 Online" || original_status == :"🌐 Online" || String.contains?(to_string(original_status), "Online")

    if is_online do
      Publisher.publish(data_topic, value_payload)
      Logger.info("[Device #{state.id}] Published reset value: #{new_value}")
    else
      Logger.info("[Device #{state.id}] Device is offline - not publishing reset value")
    end

    # Schedule next send at original frequency to continue publishing (only if online)
    timer = if is_online do
      schedule_send(original_frequency_ms)
    else
      nil
    end

    if is_online do
      Logger.info("[Device #{state.id}] Scheduled next send in #{original_frequency_ms}ms (#{original_frequency}s)")
    else
      Logger.info("[Device #{state.id}] Device is offline - not scheduling sends")
    end

    # Reset step counter to 0 and update state
    new_state = %{
      state
      | frequency: original_frequency,
        metadata: restored_metadata,
        send_timer: timer,
        step: 0  # Reset step, next will be 1
    }

    # Publish updated metadata with restored values
    publish_metadata(state.id, restored_metadata)

    {:noreply, new_state}
  end
end
