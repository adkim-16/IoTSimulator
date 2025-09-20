defmodule IotSimulator.MQTTSubscriberHandler do
  @behaviour Tortoise.Handler
  require Logger

  # Called when the handler starts
  @impl true
  def init(opts) do
    Logger.info("[MQTT Subscriber Handler] Initialized with opts: #{inspect(opts)}")
    {:ok, %{}}
  end

  @impl true
  def connection(status, state) do
    Logger.info("[MQTT Subscriber] Connection status: #{inspect(status)}")
    {:ok, state}
  end

  # Called on every message received
  @impl true
  def handle_message(["iot", "devices"], payload, state) do
    Logger.info("[MQTT Subscriber] Received message: #{payload}")
    {:ok, state}
  end

  @impl true
  def handle_message(_topic, _payload, state) do
    # ignore other topics
    {:ok, state}
  end

  # Called when a subscription is acknowledged by the broker
  @impl true
  def subscription(status, topic_filter, state) do
    Logger.info("[MQTT Subscriber] Subscription status: #{inspect(status)} for topic: #{inspect(topic_filter)}")
    {:ok, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("[MQTT Subscriber] Terminating due to: #{inspect(reason)}")
    {:ok, state}
  end
end
