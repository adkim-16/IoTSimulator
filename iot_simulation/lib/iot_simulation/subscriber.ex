defmodule IotSimulator.Subscriber do
  use GenServer

  @client_id "iot_simulator_subscriber"
  @topic "iot/devices"

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, nil, name: __MODULE__)
  end

  @impl true
  def init(_) do
    {:ok, _pid} =
      Tortoise.Connection.start_link(
        client_id: @client_id,
        server: {Tortoise.Transport.Tcp, host: mqtt_host(), port: mqtt_port()},
        handler: {IotSimulator.MQTTSubscriberHandler, []},
        subscriptions: [{@topic, 0}]
      )

    {:ok, %{}}
  end

  defp mqtt_host do
    System.get_env("MQTT_HOST") || "mqtt-broker"
  end

  defp mqtt_port do
    System.get_env("MQTT_PORT")
    |> case do
      nil -> 1883
      str when is_binary(str) -> String.to_integer(str)
      int -> int
    end
  end
end

defmodule IotSimulator.MQTTSubscriberHandler do
  @behaviour Tortoise.Handler
  require Logger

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

  @impl true
  def handle_message(["iot", "devices"], payload, state) do
    Logger.info("[MQTT Subscriber] Received message: #{payload}")
    {:ok, state}
  end

  @impl true
  def handle_message(_topic, _payload, state) do
    {:ok, state}
  end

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
