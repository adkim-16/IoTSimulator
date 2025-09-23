defmodule IotSimulator.ControlSubscriber do
  @moduledoc """
    MQTT Subscriber for receiving device control commands from Phoenix backend
  """

  use GenServer
  require Logger

  @client_id "iot_simulator_control"
  @control_topic "iot/control/device_count"
  @status_topic "iot/status/device_count"

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  def init(_) do
    # Start MQTT connection
    {:ok, _pid} =
      Tortoise.Connection.start_link(
        client_id: @client_id,
        server: {Tortoise.Transport.Tcp, host: mqtt_host(), port: mqtt_port()},
        handler: {IotSimulator.ControlSubscriberHandler, []},
        subscriptions: [{@control_topic, 1}]
      )

    Logger.info("Control Subscriber started, listening to #{@control_topic}")
    {:ok, %{}}
  end

  @doc """
    Publish device count status back to backend
  """
  def publish_device_count_status(count) do
    payload = Jason.encode!(%{
      current_count: count,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      status: "updated"
    })

    case Tortoise.publish(@client_id, @status_topic, payload, qos: 1) do
      :ok ->
        Logger.info("Published device count status: #{count}")
        {:ok, :published}
      {:ok, _ref} ->
        Logger.info("Published device count status: #{count}")
        {:ok, :published}
      {:error, reason} ->
        Logger.error("Failed to publish device count status: #{inspect(reason)}")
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
