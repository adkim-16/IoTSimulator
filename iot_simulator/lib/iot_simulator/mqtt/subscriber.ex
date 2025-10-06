defmodule IotSimulator.MQTT.Subscriber do
  @moduledoc """
    MQTT Subscriber module using Tortoise library
    Connects to the MQTT broker and subscribes to the topic for receiving messages and logging
  """

  use GenServer

  @doc """
    Starts the MQTT subscriber process
  """
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, nil, name: __MODULE__)
  end

  @doc """
    Initializes the MQTT connection and subscribes to the topic
  """
  @impl true
  def init(_) do
    client_id = "iot_simulator_subscriber_#{simulation_id()}"

    {:ok, _pid} =
      Tortoise.Connection.start_link(
        client_id: client_id,
        server: {Tortoise.Transport.Tcp, host: mqtt_host(), port: mqtt_port()},
        handler: {IotSimulator.MQTT.SubscriberHandler, []},
        subscriptions: [
          {IotSimulator.MQTT.TopicManager.simulation_data_topic(), 0},
          {IotSimulator.MQTT.TopicManager.simulation_config_topic(), 1}
        ]
      )

    {:ok, %{}}
  end

  @doc """
    Retrieves the simulation ID from environment variables
  """
  defp simulation_id do
    System.get_env("SIMULATION_ID")
  end

  @doc """
    Retrieves the MQTT broker host name
  """
  defp mqtt_host do
    System.get_env("MQTT_HOST") || "mqtt-broker"
  end

  @doc """
    Retrieves the MQTT broker port
  """
  defp mqtt_port do
    System.get_env("MQTT_PORT")
    |> case do
      nil -> 1883
      str when is_binary(str) -> String.to_integer(str)
      int -> int
    end
  end
end
