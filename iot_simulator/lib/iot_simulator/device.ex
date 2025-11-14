defmodule IotSimulator.Device do
  @moduledoc """
  Represents a single IoT device process
  Periodically publishes random sensor data to an MQTT topic
  """

  use GenServer
  require Logger

  alias IotSimulator.MQTT.DeviceAttributes
  alias IotSimulator.MQTT.{Publisher, TopicManager}

  @min_interval 10_000
  @max_interval 30_000

  @doc """
  Starts the GenServer with the given ID and optional metadata
  """
  def start_link(id, metadata \\ %{}) do
    GenServer.start_link(__MODULE__, {id, metadata}, name: via_tuple(id))
  end

  # Initializes the device state, publishes metadata once, and schedules the first data send
  @impl true
  def init({id, metadata}) do
    frequency_ms = (metadata[:frequency] || 30) * 1000  # Convert seconds to milliseconds

    # Publish device metadata ONCE when device starts
    # This includes all static metadata: location, status, battery, frequency
    publish_metadata(id, metadata)

    schedule_send(frequency_ms)
    {:ok, %{id: id, metadata: metadata, metadata_sent: true}}
  end

  # Returns a tuple for registering the device process via the Registry
  defp via_tuple(id), do: {:via, Registry, {IotSimulator.DeviceRegistry, id}}

  # Schedules the next data send after the specified interval
  defp schedule_send(interval_ms) do
    Process.send_after(self(), :send_data, interval_ms)
  end

  # Handles the :send_data message by publishing ONLY value to the MQTT topic
  # Reschedules the next send after publishing
  @impl true
  def handle_info(:send_data, state) do
    value = :rand.uniform(100)
    frequency_ms = (state.metadata[:frequency] || 30) * 1000

    # Only send VALUE - metadata should already be set from initial publish
    payload =
      Jason.encode!(%{
        id: state.id,
        value: value
      })

    ## Publish ONLY the value to the MQTT topic
    Publisher.publish(
      TopicManager.simulation_data_topic(),
      payload
    )

    Logger.debug("[Device #{state.id}] Sent value: #{value}")

    ## Reschedule the next data send
    schedule_send(frequency_ms)
    {:noreply, state}
  end

  # Publishes device metadata once when device initializes
  # Note: Does NOT include value field - value will be empty initially
  defp publish_metadata(id, metadata) do
    # Format frequency using DeviceAttributes
    frequency_seconds = metadata[:frequency] || 30
    frequency_str = DeviceAttributes.format_frequency(frequency_seconds)

    payload =
      Jason.encode!(%{
        id: id,
        event: "device_metadata",
        location: metadata[:location] || "",
        status: metadata[:status] || "🌐 Online",
        battery: metadata[:battery] || "",
        frequency: frequency_str,
        device_type: metadata[:device_type] || ""
        # Note: value is NOT included - it should be empty initially
      })

    Publisher.publish(
      TopicManager.simulation_data_topic(),
      payload
    )

    Logger.info("[Device #{id}] Published metadata: #{payload}")
  end

  @doc """
  Returns the number of registered devices in the registry
  """
  def count_running_devices do
    Registry.count(IotSimulator.DeviceRegistry)
  end
end
