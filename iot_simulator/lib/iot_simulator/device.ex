defmodule IotSimulator.Device do
  @moduledoc """
    Represents a single IoT device process
    Periodically publishes random sensor data to an MQTT topic
  """

  use GenServer
  require Logger

  @min_interval 10_000
  @max_interval 30_000

  @doc """
    Starts the GenServer with the given ID
  """
  def start_link(id) do
    GenServer.start_link(__MODULE__, id, name: via_tuple(id))
  end

  @doc """
    Initializes the device state and schedules the first data send
  """
  @impl true
  def init(id) do
    schedule_send()
    {:ok, %{id: id}}
  end

  @doc """
    Returns a tuple for registering the device process via the Registry
  """
  defp via_tuple(id), do: {:via, Registry, {IotSimulator.DeviceRegistry, id}}

  @doc """
    Schedules the next data send after a random interval
  """
  defp schedule_send do
    interval = :rand.uniform(@max_interval - @min_interval) + @min_interval
    Process.send_after(self(), :send_data, interval)
  end

  @doc """
    Handles the :send_data message by publishing data to the MQTT topic
    Reschedules the next send after publishing
  """
  @impl true
  def handle_info(:send_data, state) do
    value = :rand.uniform(100)
    payload = Jason.encode!(%{id: state.id, value: value})

    ## Publish the data to the MQTT topic
    IotSimulator.MQTT.Publisher.publish(IotSimulator.MQTT.TopicManager.simulation_data_topic(), payload)
    Logger.info("[Device #{state.id}] Sent: #{payload}")

    ## Reschedule the next data send
    schedule_send()
    {:noreply, state}
  end

  @doc """
    Returns the number of registered devices in the registry
  """
  def count_running_devices do
    Registry.count(IotSimulator.DeviceRegistry)
  end
end
