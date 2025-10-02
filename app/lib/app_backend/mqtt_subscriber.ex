defmodule AppBackend.MQTTSubscriber do
  @moduledoc """
    MQTT Subscriber for receiving device status updates from IoT simulation
  """

  use GenServer
  require Logger

  @client_id "backend_status_subscriber"
  @status_topic "iot/status/device_count"
  @telemetry_topic "iot/devices"

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  def init(_) do
    # Start MQTT connection
    {:ok, _pid} =
      Tortoise.Connection.start_link(
        client_id: @client_id,
        server: {Tortoise.Transport.Tcp, host: mqtt_host(), port: mqtt_port()},
        handler: {AppBackend.MQTTSubscriberHandler, []},
        subscriptions: [
          {@status_topic, 1},
          {@telemetry_topic, 0}
        ]
      )

    Logger.info("MQTT Subscriber started, listening to #{@status_topic} and #{@telemetry_topic}")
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
