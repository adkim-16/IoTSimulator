defmodule AppBackend.MQTT.Publisher do
  use GenServer
  require Logger

  alias AppBackend.MQTT.TopicManager

  @client_id "app_backend_publisher"

  @doc """
  Starts the MQTT publisher process
  """
  def start_link(_) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @doc """
  Initializes the client MQTT connection to the broker and sets up the publisher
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

    Logger.info("[MQTT Publisher] Connected to #{mqtt_host()}:#{mqtt_port()}")
    {:ok, %{}}
  end

  @doc """
  Publishes a message to the specified MQTT topic with given options
  """
  def publish(topic, payload, opts \\ [qos: 1]) do
    Tortoise.publish(@client_id, topic, payload, opts)
  end

  @doc """
  Sets the desired device count for a simulation by publishing to its config topic.
  Optionally accepts device_metadata list to send device metadata to IoT simulator.
  """
  def set_device_count(sim_id, count, device_metadata \\ nil) when is_integer(count) and count >= 0 do
    topic = TopicManager.simulation_config_topic(sim_id)

    # Send device metadata first if provided
    if device_metadata && is_list(device_metadata) && length(device_metadata) > 0 do
      send_devices_metadata(sim_id, device_metadata)
      Logger.info("Sent metadata for #{length(device_metadata)} devices before setting device count")
    end

    payload =
      Jason.encode!(%{
        command: "set_device_count",
        count: count,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      })

    Logger.info(
      "Published set_device_count=#{count} to #{topic} at #{DateTime.utc_now() |> DateTime.to_iso8601()}"
    )

    publish(topic, payload, retain: true)
  end

  @doc """
  Requests the current device count for a simulation by publishing to its config topic
  """
  def get_device_count(sim_id) do
    topic = TopicManager.simulation_config_topic(sim_id)

    payload =
      Jason.encode!(%{
        command: "get_device_count",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      })

    publish(topic, payload)
  end

  @doc """
  Sends device metadata to the IoT simulator for a specific device.
  Sends DeviceModel ranges (frequency_range, battery_range) for IoT simulator to generate random values.
  """
  def send_device_metadata(sim_id, device_metadata) do
    device_id = device_metadata["id"] || device_metadata[:id]
    topic = TopicManager.device_metadata_topic(sim_id, device_id)

    # Send all metadata including actual values (not just ranges)
    # Phoenix generates everything, IoT Simulator uses what Phoenix sends
    payload =
      Jason.encode!(%{
        event: "device_initialized",
        sim_id: sim_id,
        id: device_id,
        device_type: device_metadata["device_type"] || device_metadata[:device_type] || "",
        location: device_metadata["location"] || device_metadata[:location] || "",
        status: device_metadata["status"] || device_metadata[:status] || "🌐 Online",
        battery: device_metadata["battery"] || device_metadata[:battery] || "",  # Send actual battery value
        frequency: device_metadata["frequency"] || device_metadata[:frequency] || "",  # Send actual frequency value
        battery_range: device_metadata["battery_range"] || device_metadata[:battery_range] || %{"min" => 1, "max" => 100},
        unit: device_metadata["unit"] || device_metadata[:unit] || "units",
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      })

    Logger.info("Published device metadata (ranges) for device #{device_id} to #{topic}")
    publish(topic, payload, retain: true)
  end

  @doc """
  Sends device metadata for multiple devices to the IoT simulator
  """
  def send_devices_metadata(sim_id, devices) when is_list(devices) do
    Enum.each(devices, fn device ->
      send_device_metadata(sim_id, device)
    end)
  end

  # Helper to parse frequency string to seconds
  defp parse_frequency_to_seconds(nil), do: 30
  defp parse_frequency_to_seconds("every 1 min"), do: 60
  defp parse_frequency_to_seconds(freq) when is_binary(freq) do
    case Regex.run(~r/every (\d+)s/, freq) do
      [_, seconds_str] ->
        case Integer.parse(seconds_str) do
          {seconds, _} -> seconds
          :error -> 30
        end
      _ -> 30
    end
  end
  defp parse_frequency_to_seconds(seconds) when is_integer(seconds), do: seconds
  defp parse_frequency_to_seconds(_), do: 30

  # Helper to parse battery percentage
  defp parse_battery_percent(nil), do: Enum.random(1..100)
  defp parse_battery_percent(battery) when is_integer(battery), do: battery
  defp parse_battery_percent(battery) when is_binary(battery) do
    case Integer.parse(String.replace(battery, "%", "")) do
      {percent, _} -> percent
      :error -> Enum.random(1..100)
    end
  end
  defp parse_battery_percent(_), do: Enum.random(1..100)

  # Retrieves the MQTT broker host name from environment variables or defaults
  defp mqtt_host do
    System.get_env("MQTT_HOST") || "mqtt-broker"
  end

  # Retrieves the MQTT broker port from environment variables or defaults
  defp mqtt_port do
    String.to_integer(System.get_env("MQTT_PORT") || "1883")
  end
end
