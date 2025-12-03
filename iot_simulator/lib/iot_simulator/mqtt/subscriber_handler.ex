defmodule IotSimulator.MQTT.SubscriberHandler do
  @moduledoc """
  Handles MQTT control and device messages for device management
  """

  @behaviour Tortoise.Handler
  require Logger

  # Initializes the MQTT subscriber handler
  @impl true
  def init(opts) do
    Logger.info("[MQTT Subscriber Handler] Initialized with opts: #{inspect(opts)}")
    {:ok, %{}}
  end

  # Handles simulation configuration messages
  @impl true
  def handle_message(["iot", "control", "config", simulation_id], payload, state) do
    Logger.info(
      "[Control Config] Received configuration for simulation #{simulation_id}: #{payload}"
    )

    case Jason.decode(payload) do
      {:ok, %{"command" => "set_device_count", "count" => count} = data} ->
        # Extract device_types list from payload (if provided) - these are in order from Phoenix
        device_types = Map.get(data, "device_types", nil)

        # Extract per-device emit frequencies (seconds) in order, if provided
        device_frequencies = Map.get(data, "device_frequencies", nil)

        Logger.info(
          "[Control Config] Setting device count to: #{count} for simulation #{simulation_id} " <>
            "with device types (#{if device_types, do: length(device_types), else: 0}) " <>
            "and device frequencies (#{if device_frequencies, do: length(device_frequencies), else: 0}) " <>
            "- types: #{inspect(device_types)}, frequencies: #{inspect(device_frequencies)}"
        )

        # Set SIMULATION_ID environment variable for this simulation so DeviceManager and Device know which simulation
        # This allows DeviceManager to use the correct sim_id when creating devices
        old_sim_id = System.get_env("SIMULATION_ID")
        System.put_env("SIMULATION_ID", simulation_id)
        Logger.info("[Control Config] Set SIMULATION_ID to: #{simulation_id} (was: #{old_sim_id || "nil"})")

        IotSimulator.DeviceManager.set_device_count(count, device_types, device_frequencies)

        payload =
          Jason.encode!(%{
            current_count: count,
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            status: "updated"
          })

        status_topic = "iot/status/config/#{simulation_id}"
        Logger.info("[Control Config] Publishing status to: #{status_topic}")

        case IotSimulator.MQTT.Publisher.publish(
               status_topic,
               payload
             ) do
          :ok ->
            Logger.info("Published device count status: #{count}")
            {:ok, :published}

          {:ok, _ref} ->
            Logger.info("Published device count status: #{count}")
            {:ok, :published}

          {:error, reason} ->
            Logger.error("Failed to publish device count status: #{inspect(reason)}")
            {:error, reason}
        end

      {:ok, %{"command" => "get_device_count"}} ->
        current_count = IotSimulator.DeviceManager.device_count()
        Logger.info("Current device count: #{current_count}")

        payload =
          Jason.encode!(%{
            current_count: current_count,
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            status: "updated"
          })

        case IotSimulator.MQTT.Publisher.publish(
               IotSimulator.MQTT.TopicManager.simulation_config_status_topic(),
               payload
             ) do
          :ok ->
            Logger.info("Published device count status: #{current_count}")
            {:ok, :published}

          {:ok, _ref} ->
            Logger.info("Published device count status: #{current_count}")
            {:ok, :published}

          {:error, reason} ->
            Logger.error("Failed to publish device count status: #{inspect(reason)}")
            {:error, reason}
        end

      {:ok, data} ->
        Logger.warning("Unknown control command: #{inspect(data)}")

      {:error, _} ->
        Logger.error("Failed to parse control message: #{payload}")
    end

    {:ok, state}
  end

  # Handles device control messages from backend
  # Topic: simulations/{sim_id}/devices/{device_id}/control
  @impl true
  def handle_message(["simulations", sim_id, "devices", device_id, "control"], payload, state) do
    Logger.info("[Control] Received control for simulation_#{sim_id}, device_#{device_id}: #{payload}")

    case Jason.decode(payload) do
      {:ok, command_map} ->
        Logger.info("[Control] Decoded command: #{inspect(command_map)}")

        {status, message} = handle_device_control(sim_id, device_id, command_map)

        ack_topic = IotSimulator.MQTT.TopicManager.device_control_ack_topic(sim_id, device_id)

        ack_payload =
          Jason.encode!(%{
            status: status,
            device_id: device_id,
            simulation_id: sim_id,
            command: command_map,
            message: message,
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
          })

        Logger.info("[Control] Sending ACK to topic: #{ack_topic}")
        case IotSimulator.MQTT.Publisher.publish(ack_topic, ack_payload) do
          :ok -> Logger.info("[Control] ACK sent successfully")
          {:ok, _ref} -> Logger.info("[Control] ACK sent successfully")
          {:error, reason} -> Logger.error("[Control] Failed to send ACK: #{inspect(reason)}")
        end

      {:error, reason} ->
        Logger.error("[Control] Failed to parse control command: #{inspect(reason)}")
        ack_topic = IotSimulator.MQTT.TopicManager.device_control_ack_topic(sim_id, device_id)
        error_payload = Jason.encode!(%{
          status: "error",
          device_id: device_id,
          simulation_id: sim_id,
          error: "Failed to parse command: #{inspect(reason)}",
          timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
        })
        IotSimulator.MQTT.Publisher.publish(ack_topic, error_payload)
    end

    {:ok, state}
  end

  defp handle_device_control(sim_id, device_id, %{"command" => "on"}) do
    device_id_int = parse_device_id(device_id)

    case IotSimulator.Device.set_status(device_id_int, "on") do
      :ok ->
        Logger.info("[Control] Device #{device_id} turned on")
        {:ok, "Device turned on"}
      {:error, reason} ->
        Logger.error("[Control] Failed to turn on device #{device_id}: #{inspect(reason)}")
        {:error, "Failed to turn on device: #{inspect(reason)}"}
    end
  end

  defp handle_device_control(sim_id, device_id, %{"command" => "off"}) do
    device_id_int = parse_device_id(device_id)

    case IotSimulator.Device.set_status(device_id_int, "off") do
      :ok ->
        Logger.info("[Control] Device #{device_id} turned off")
        {:ok, "Device turned off"}
      {:error, reason} ->
        Logger.error("[Control] Failed to turn off device #{device_id}: #{inspect(reason)}")
        {:error, "Failed to turn off device: #{inspect(reason)}"}
    end
  end

  defp handle_device_control(sim_id, device_id, %{"command" => "reset"}) do
    device_id_int = parse_device_id(device_id)

    case IotSimulator.Device.reset_device(device_id_int) do
      :ok ->
        Logger.info("[Control] Device #{device_id} reset")
        {:ok, "Device reset"}
      {:error, reason} ->
        Logger.error("[Control] Failed to reset device #{device_id}: #{inspect(reason)}")
        {:error, "Failed to reset device: #{inspect(reason)}"}
    end
  end

  defp handle_device_control(sim_id, device_id, %{"command" => "config_freq", "interval" => interval})
      when is_integer(interval) and interval > 0 and interval <= 3600 do
    device_id_int = parse_device_id(device_id)

    case IotSimulator.Device.update_frequency(device_id_int, interval) do
      :ok ->
        Logger.info("[Control] Device #{device_id} frequency updated to #{interval}s")
        {:ok, "Frequency updated to #{interval} seconds"}
      {:error, reason} ->
        Logger.error("[Control] Failed to update frequency for device #{device_id}: #{inspect(reason)}")
        {:error, "Failed to update frequency: #{inspect(reason)}"}
    end
  end

  defp handle_device_control(_sim_id, _device_id, command) do
    {:error, "Unknown or invalid command: #{inspect(command)}"}
  end

  # Helper to parse device_id (can be string or integer)
  defp parse_device_id(device_id) when is_binary(device_id) do
    case Integer.parse(device_id) do
      {id, _} -> id
      :error -> device_id
    end
  end

  defp parse_device_id(device_id) when is_integer(device_id), do: device_id
  defp parse_device_id(device_id), do: device_id

  @impl true
  def handle_message(topic, payload, state) do
    Logger.warn("="<>String.duplicate("=", 70))
    Logger.warn("[MQTT] UNMATCHED MESSAGE!")
    Logger.warn("[MQTT] Topic (as list): #{inspect(topic)}")
    Logger.warn("[MQTT] Topic (joined): #{Enum.join(topic, "/")}")
    Logger.warn("[MQTT] Payload: #{payload}")
    Logger.warn("[MQTT] Topic list length: #{length(topic)}")
    Logger.warn("[MQTT] Each element type:")
    Enum.with_index(topic) |> Enum.each(fn {element, idx} ->
      Logger.warn("  [#{idx}]: #{inspect(element)} (type: #{inspect(:erlang.phun_type(element))})")
    end)
    Logger.warn("="<>String.duplicate("=", 70))
    {:ok, state}
  end

  # Handles connection status changes
  @impl true
  def connection(status, state) do
    Logger.info("[MQTT Subscriber] Connection status: #{inspect(status)}")
    {:ok, state}
  end

  # Handles subscription acknowledgments
  @impl true
  def subscription(status, topic_filter, state) do
    Logger.info(
      "[MQTT Subscriber] Subscription status: #{inspect(status)} for topic: #{inspect(topic_filter)}"
    )

    {:ok, state}
  end

  # Handles termination of the handler
  @impl true
  def terminate(reason, state) do
    Logger.info("[MQTT Subscriber] Terminating due to: #{inspect(reason)}")
    {:ok, state}
  end
end
