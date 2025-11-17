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

  # Handles device control messages (To be implemented)
  @impl true
  def handle_message(["iot", "devices", simulation_id, device_id], payload, state) do
    Logger.info(
      "[Device] Received message for simulation_#{simulation_id} device_#{device_id}: #{payload}"
    )

    # Handle device control messages
    {:ok, state}
  end

  # Ignores all other messages (including device metadata - not used in Ellie's approach)
  @impl true
  def handle_message(_topic, _payload, state) do
    Logger.debug("[MQTT Subscriber Handler] Received message on topic #{inspect(_topic)}: #{_payload}")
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
