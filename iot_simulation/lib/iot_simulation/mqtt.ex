defmodule IotSimulator.MQTT do
  use GenServer

  @client_id "iot_simulator_publisher"

  @doc """
    Starts the MQTT publisher process
  """
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, nil, name: __MODULE__)
  end

  @doc """
    Initializes the MQTT connection to the broker
  """
  @impl true
  def init(_) do
    {:ok, _pid} =
      Tortoise.Connection.start_link(
        client_id: @client_id,
        server: {Tortoise.Transport.Tcp, host: mqtt_host(), port: mqtt_port()},
        handler: {Tortoise.Handler.Logger, []},
        subscriptions: []
      )

    {:ok, %{}}
  end

  @doc """
    Publishes a message to the specified MQTT topic
  """
  def publish(topic, payload) do
    Tortoise.publish(@client_id, topic, payload, qos: 0)
  end

  @doc """
    Retrieves the MQTT broker host name
  """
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
