defmodule IotSimulator.Device do
  use GenServer
  require Logger

  @mqtt_topic "iot/devices"
  @min_interval 10_000   # 10 seconds
  @max_interval 30_000   # 30 seconds

  def start_link(id) do
    GenServer.start_link(__MODULE__, id, name: via_tuple(id))
  end

  defp via_tuple(id), do: {:via, Registry, {IotSimulator.DeviceRegistry, id}}

  @impl true
  def init(id) do
    schedule_send()
    {:ok, %{id: id}}
  end

  defp schedule_send do
    interval = :rand.uniform(@max_interval - @min_interval) + @min_interval
    Process.send_after(self(), :send_data, interval)
  end

  @impl true
  def handle_info(:send_data, state) do
    value = :rand.uniform(100)
    payload = Jason.encode!(%{id: state.id, value: value})

    IotSimulator.MQTT.publish(@mqtt_topic, payload)
    Logger.info("[Device #{state.id}] Sent: #{payload}")

    schedule_send()
    {:noreply, state}
  end
end
