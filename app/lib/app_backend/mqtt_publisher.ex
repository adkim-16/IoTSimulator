defmodule AppBackend.MQTTPublisher do
  @moduledoc """
    MQTT Publisher for sending device control commands to IoT simulation
  """

  use GenServer
  require Logger

  @client_id "backend_device_controller"

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  def init(_) do
    # Start MQTT connection
    {:ok, _pid} =
      Tortoise.Connection.start_link(
        client_id: @client_id,
        server: {Tortoise.Transport.Tcp, host: mqtt_host(), port: mqtt_port()},
        handler: {Tortoise.Handler.Logger, []},
        subscriptions: []
      )

    Logger.info("MQTT Publisher started, connected to #{mqtt_host()}:#{mqtt_port()}")
    {:ok, %{}}
  end

  @doc """
    Send device count command to IoT simulation
  """
  def set_device_count(simulation_id, count) when is_integer(count) and count >= 0 do
    control_topic = "iot/control/device_count/#{simulation_id}"

    payload = Jason.encode!(%{
      command: "set_device_count",
      count: count,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    })

    case Tortoise.publish(@client_id, control_topic, payload, qos: 1) do
      :ok ->
        Logger.info("Published device count command: #{count}")
        {:ok, :published}
      {:ok, _ref} ->
        Logger.info("Published device count command: #{count}")
        {:ok, :published}
      {:error, reason} ->
        Logger.error("Failed to publish device count: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
    Get current device count from IoT simulation
  """
  def get_device_count(simulation_id) do
    control_topic = "iot/control/device_count/#{simulation_id}"

    payload = Jason.encode!(%{
      command: "get_device_count",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    })

    case Tortoise.publish(@client_id, control_topic, payload, qos: 1) do
      :ok ->
        Logger.info("Published get device count command")
        {:ok, :published}
      {:ok, _ref} ->
        Logger.info("Published get device count command")
        {:ok, :published}
      {:error, reason} ->
        Logger.error("Failed to publish get device count: #{inspect(reason)}")
        {:error, reason}
    end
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
