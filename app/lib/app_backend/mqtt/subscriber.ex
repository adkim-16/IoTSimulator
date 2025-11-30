defmodule AppBackend.MQTT.Subscriber do
  @moduledoc """
  MQTT Subscriber client that connects to the broker, subscribes to topics, and handles incoming messages
  """

  use GenServer
  require Logger

  alias AppBackend.Simulations
  alias AppBackend.MQTT.{TopicManager, SubscriberHandler}

  @client_id "app_backend_subscriber"

  @doc """
  Starts the MQTT subscriber process
  """
  def start_link(_) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @doc """
  Initializes the client MQTT connection to the broker and sets up subscriptions
  """
  @impl true
  def init(_) do
    # Dynamically build subscriptions based on current simulations in the database
    subs =
      Simulations.list_simulations()
      |> Enum.flat_map(&build_subscriptions_for/1)

    # Add subscription to device metadata topics (wildcard pattern matches all simulations)
    metadata_subscription = {TopicManager.device_metadata_topic_pattern(), 0}
    control_ack_subscription = {TopicManager.device_control_ack_topic_pattern(), 1}
    all_subs = subs ++ [metadata_subscription, control_ack_subscription]

    {:ok, _pid} =
      Tortoise.Connection.start_link(
        client_id: @client_id,
        server: {Tortoise.Transport.Tcp, host: mqtt_host(), port: mqtt_port()},
        handler: {SubscriberHandler, []},
        subscriptions: all_subs
      )

    Logger.info("[MQTT Subscriber] Started for #{length(all_subs)} subscriptions (including metadata pattern)")
    {:ok, %{}}
  end

  # Builds the subscription list for a given simulation
  defp build_subscriptions_for(sim) do
    [
      {TopicManager.simulation_data_topic(sim.id), 0},
      {TopicManager.simulation_config_status_topic(sim.id), 1}
    ]
  end

  # Retrieves the MQTT broker host name
  defp mqtt_host do
    System.get_env("MQTT_HOST") || "mqtt-broker"
  end

  # Retrieves the MQTT broker port
  defp mqtt_port do
    String.to_integer(System.get_env("MQTT_PORT") || "1883")
  end
end
