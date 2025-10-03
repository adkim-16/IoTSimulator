defmodule AppBackend.MQTT.Publisher do
  use GenServer
  require Logger

  @client_id "app_backend_publisher"

  def start_link(_) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @impl true
  def init(_) do
    {:ok, _pid} =
      Tortoise.Connection.start_link(
        client_id: @client_id,
        server: {Tortoise.Transport.Tcp, host: mqtt_host(), port: mqtt_port()},
        handler: {Tortoise.Handler.Logger, []},
        subscriptions: []
      )

    Logger.info("[MQTT Publisher] Connected to #{mqtt_host()}:#{mqtt_port()}")
    {:ok, %{}}
  end

  def publish(topic, payload, opts \\ [qos: 1]) do
    Tortoise.publish(@client_id, topic, payload, opts)
  end

  def set_device_count(sim_id, count) when is_integer(count) and count >= 0 do
    topic = AppBackend.MQTT.TopicManager.device_control_topic(sim_id)
    payload =
      Jason.encode!(%{
        command: "set_device_count",
        count: count,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      })

    Logger.info("Published set_device_count=#{count} to #{topic} at #{DateTime.utc_now() |> DateTime.to_iso8601()}")
    publish(topic, payload, retain: true)
  end

  def get_device_count(sim_id) do
    topic = AppBackend.MQTT.TopicManager.device_control_topic(sim_id)
    payload =
      Jason.encode!(%{
        command: "get_device_count",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      })

    publish(topic, payload)
  end

  defp mqtt_host, do: System.get_env("MQTT_HOST") || "mqtt-broker"
  defp mqtt_port, do: String.to_integer(System.get_env("MQTT_PORT") || "1883")
end
