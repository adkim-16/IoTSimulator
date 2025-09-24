defmodule AppBackend.MQTTSubscriberHandler do
  @moduledoc """
  Handles MQTT status messages from IoT simulation
  """

  @behaviour Tortoise.Handler
  require Logger

  @doc """
  Called when the handler starts
  """
  @impl true
  def init(opts) do
    Logger.info("[MQTT Subscriber Handler] Initialized with opts: #{inspect(opts)}")
    {:ok, %{}}
  end

  @doc """
  Handle device status updates from IoT simulation
  """
  @impl true
  def handle_message(["iot", "status", "device_count"], payload, state) do
    Logger.info("[MQTT Subscriber] Received status message: #{payload}")

    case Jason.decode(payload) do
      {:ok, %{"current_count" => count, "status" => "updated"}} ->
        Logger.info("Device count updated to: #{count}")
        Phoenix.PubSub.broadcast(AppBackend.PubSub, "device_updates", {:device_count_updated, count})

      {:ok, %{"current_count" => count}} ->
        Logger.info("Device count received: #{count}")
        Phoenix.PubSub.broadcast(AppBackend.PubSub, "device_updates", {:device_count_updated, count})

      {:ok, data} ->
        Logger.warning("Unknown status message format: #{inspect(data)}")

      {:error, _} ->
        Logger.error("Failed to parse status message: #{payload}")
    end

    {:ok, state}
  end

  @doc """
  Stream device telemetry to LiveView status panel
  """
  @impl true
  def handle_message(["iot", "devices"], payload, state) do
    Logger.info("[MQTT Subscriber] Telemetry: #{payload}")

    entry =
      case Jason.decode(payload) do
        {:ok, map} when is_map(map) -> map
        _ -> %{raw: payload}
      end

    Phoenix.PubSub.broadcast(AppBackend.PubSub, "device_updates", {:device_status_append, entry})
    Phoenix.PubSub.broadcast(AppBackend.PubSub, "device_updates", {:device_value_append, entry})
    {:ok, state}
  end

  @doc """
  Ignore messages from other topics
  """
  @impl true
  def handle_message(_topic, _payload, state) do
    {:ok, state}
  end

  @doc """
  Called when the connection status changes
  """
  @impl true
  def connection(status, state) do
    Logger.info("[MQTT Subscriber] Connection status: #{inspect(status)}")
    {:ok, state}
  end

  @doc """
  Called when a subscription is acknowledged by the broker
  """
  @impl true
  def subscription(status, topic_filter, state) do
    Logger.info(
      "[MQTT Subscriber] Subscription status: #{inspect(status)} for topic: #{inspect(topic_filter)}"
    )

    {:ok, state}
  end

  @doc """
  Called when the handler is terminating
  """
  @impl true
  def terminate(reason, state) do
    Logger.info("[MQTT Subscriber] Terminating due to: #{inspect(reason)}")
    {:ok, state}
  end
end
