defmodule IotSimulator.MQTT.Subscriber do
  @moduledoc """
  MQTT Subscriber module using Tortoise library
  Connects to the MQTT broker and subscribes to the topic for receiving messages and logging
  """

  use GenServer

  alias IotSimulator.MQTT.{SubscriberHandler, TopicManager}

  @doc """
  Starts the MQTT subscriber process
  """
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, nil, name: __MODULE__)
  end

  # Initializes the MQTT connection and subscribes to the topic
  @impl true
  def init(_) do
    require Logger
    sim_id = simulation_id()
    client_id = "iot_simulator_subscriber_#{sim_id || "unknown"}"

    # Subscribe to config topic with wildcard to receive commands for ANY simulation
    # Phoenix publishes to: iot/control/config/{simulation_id}
    # We subscribe to: iot/control/config/+ (wildcard) to receive messages for any simulation
    # This allows one IoT Simulator instance to handle multiple simulations
    config_topic = "iot/control/config/+"
    control_topic = "simulations/+/devices/+/control"

    Logger.info("[MQTT Subscriber] Starting subscriber with SIMULATION_ID=#{sim_id || "nil"}, subscribing to: #{config_topic} and #{control_topic}")

    {:ok, _pid} =
      Tortoise.Connection.start_link(
        client_id: client_id,
        server: {Tortoise.Transport.Tcp, host: mqtt_host(), port: mqtt_port()},
        handler: {SubscriberHandler, []},
        subscriptions: [
          {config_topic, 1},      # Subscribe to config commands
          {control_topic, 1}      # Subscribe to device control messages
        ]
      )

    Logger.info("[MQTT Subscriber] Successfully subscribed to config topic: #{config_topic}")
    Logger.info("[MQTT Subscriber] Successfully subscribed to control topic: #{control_topic}")

    {:ok, %{}}
  end

  # Retrieves the simulation ID from environment variables
  defp simulation_id do
    System.get_env("SIMULATION_ID")
  end

  # Retrieves the MQTT broker host name
  defp mqtt_host do
    System.get_env("MQTT_HOST") || "mqtt-broker"
  end

  # Retrieves the MQTT broker port
  defp mqtt_port do
    System.get_env("MQTT_PORT")
    |> case do
      nil -> 1883
      str when is_binary(str) -> String.to_integer(str)
      int -> int
    end
  end
end
