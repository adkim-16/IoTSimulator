defmodule IotSimulator.ControlSubscriberHandler do
  @moduledoc """
    Handles MQTT control messages for device management
  """

  @behaviour Tortoise.Handler
  require Logger

  @doc """
    Called when the handler starts
  """
  @impl true
  def init(opts) do
    Logger.info("[Control Subscriber Handler] Initialized with opts: #{inspect(opts)}")
    {:ok, %{}}
  end

  @doc """
    Handle device control commands
  """
  @impl true
  def handle_message(["iot", "control", "device_count", _simulation_id], payload, state) do
    Logger.info("[Control Subscriber] Received control message: #{payload}")

    case Jason.decode(payload) do
      {:ok, %{"command" => "set_device_count", "count" => count}} ->
        Logger.info("Setting device count to: #{count}")
        IotSimulator.DeviceManager.set_device_count(count)
        IotSimulator.ControlSubscriber.publish_device_count_status(count)

      {:ok, %{"command" => "get_device_count"}} ->
        current_count = IotSimulator.DeviceManager.device_count()
        Logger.info("Current device count: #{current_count}")
        IotSimulator.ControlSubscriber.publish_device_count_status(current_count)

      {:ok, data} ->
        Logger.warning("Unknown control command: #{inspect(data)}")

      {:error, _} ->
        Logger.error("Failed to parse control message: #{payload}")
    end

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
    Logger.info("[Control Subscriber] Connection status: #{inspect(status)}")
    {:ok, state}
  end

  @doc """
    Called when a subscription is acknowledged by the broker
  """
  @impl true
  def subscription(status, topic_filter, state) do
    Logger.info(
      "[Control Subscriber] Subscription status: #{inspect(status)} for topic: #{inspect(topic_filter)}"
    )
    {:ok, state}
  end

  @doc """
    Called when the handler is terminating
  """
  @impl true
  def terminate(reason, state) do
    Logger.info("[Control Subscriber] Terminating due to: #{inspect(reason)}")
    {:ok, state}
  end
end
