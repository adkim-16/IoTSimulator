defmodule AppBackend.MQTT.Subscriber do
  @moduledoc """
  MQTT Subscriber client that connects to the broker, subscribes to topics, and handles incoming messages
  """

  use GenServer
  require Logger

  alias AppBackend.Simulations
  alias AppBackend.MQTT.TopicManager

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
    subs = Simulations.list_simulations()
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

  @doc """
  Builds the subscription list for a given simulation
  """
  defp build_subscriptions_for(sim) do
    [
      {TopicManager.simulation_data_topic(sim.id), 0},
      {TopicManager.simulation_config_status_topic(sim.id), 1}
    ]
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
    String.to_integer(System.get_env("MQTT_PORT") || "1883")
  end
end
