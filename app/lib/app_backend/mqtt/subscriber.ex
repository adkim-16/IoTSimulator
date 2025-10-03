defmodule AppBackend.MQTT.Subscriber do
  use GenServer
  require Logger

  @client_id "app_backend_subscriber"

  def start_link(_) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @impl true
  def init(_) do
    subs = AppBackend.Simulations.list_simulations()
    |> Enum.flat_map(&build_subscriptions_for/1)

    {:ok, _pid} =
      Tortoise.Connection.start_link(
        client_id: @client_id,
        server: {Tortoise.Transport.Tcp, host: mqtt_host(), port: mqtt_port()},
        handler: {AppBackend.MQTT.SubscriberHandler, []},
        subscriptions: subs
      )

    Logger.info("[MQTT Subscriber] Started for #{length(subs)} subscriptions")
    {:ok, %{}}
  end

  defp build_subscriptions_for(sim) do
    [
      {AppBackend.MQTT.TopicManager.device_data_topic(sim.id), 0},
      {AppBackend.MQTT.TopicManager.device_status_topic(sim.id), 1}
    ]
  end

  defp mqtt_host, do: System.get_env("MQTT_HOST") || "mqtt-broker"
  defp mqtt_port, do: String.to_integer(System.get_env("MQTT_PORT") || "1883")
end
