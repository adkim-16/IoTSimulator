defmodule IotSimulator.MQTT.SubscriberHandler do
  @moduledoc """
  Handles MQTT control and device messages for device management
  """

  @behaviour Tortoise.Handler
  require Logger

  @doc """
  Initializes the MQTT subscriber handler
  """
  @impl true
  def init(opts) do
    Logger.info("[MQTT Subscriber Handler] Initialized with opts: #{inspect(opts)}")
    {:ok, %{}}
  end

  @doc """
  Handles simulation configuration messages
  """
  @impl true
  def handle_message(["iot", "control", "config", simulation_id], payload, state) do
    Logger.info("[Control Config] Received configuration for simulation #{simulation_id}: #{payload}")

    case Jason.decode(payload) do
      {:ok, %{"command" => "set_device_count", "count" => count}} ->
        Logger.info("Setting device count to: #{count}")
        IotSimulator.DeviceManager.set_device_count(count)
        payload =
          Jason.encode!(%{
            current_count: count,
            timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
            status: "updated"
          })
        case IotSimulator.MQTT.Publisher.publish(
               IotSimulator.MQTT.TopicManager.simulation_config_status_topic(),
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

  @doc """
  Handles device control messages (To be implemented)
  """
  @impl true
  def handle_message(["iot", "devices", simulation_id, device_id], payload, state) do
    Logger.info("[Device] Received message for simulation_#{simulation_id} device_#{device_id}: #{payload}")
    # Handle device control messages
    {:ok, state}
  end

  @doc """
  Ignores all other messages
  """
  @impl true
  def handle_message(_topic, _payload, state) do
    {:ok, state}
  end

  @doc """
  Handles connection status changes
  """
  @impl true
  def connection(status, state) do
    Logger.info("[MQTT Subscriber] Connection status: #{inspect(status)}")
    {:ok, state}
  end

  @doc """
  Handles subscription acknowledgments
  """
  @impl true
  def subscription(status, topic_filter, state) do
    Logger.info("[MQTT Subscriber] Subscription status: #{inspect(status)} for topic: #{inspect(topic_filter)}")
    {:ok, state}
  end

  @doc """
  Handles termination of the handler
  """
  @impl true
  def terminate(reason, state) do
    Logger.info("[MQTT Subscriber] Terminating due to: #{inspect(reason)}")
    {:ok, state}
  end
end
