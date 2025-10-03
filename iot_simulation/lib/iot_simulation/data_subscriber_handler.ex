defmodule IotSimulator.DataSubscriberHandler do
  @moduledoc """
    Implements the Tortoise.Handler behaviour for handling MQTT messages
    Receives and logs messages from the MQTT broker
  """

  ## Overrides for Tortoise.Handler behaviour for better logging and message handling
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
    Called on every message received
  """
  @impl true
  def handle_message(["iot", "devices"], payload, state) do
    Logger.info("[MQTT Subscriber] Received message: #{payload}")
    {:ok, state}
  end

  @doc """
    Ignores messages from other topics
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
