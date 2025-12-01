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
  Optionally accepts device_metadata list to extract device_types for IoT simulator.
  IoT Simulator will generate all metadata itself but use provided device types in order.
  """
  def set_device_count(sim_id, count, device_metadata \\ nil) when is_integer(count) and count >= 0 do
    topic = TopicManager.simulation_config_topic(sim_id)

    # Extract device_types list from device_metadata in order (for type distribution)
    # This ensures device types match the order from model_quantities (e.g., 7 air sensors, 3 HVAC fans)
    device_types =
      if device_metadata && is_list(device_metadata) && length(device_metadata) > 0 do
        device_metadata
        |> Enum.map(fn device -> device["device_type"] || device[:device_type] || "" end)
        |> Enum.filter(&(&1 != ""))
      else
        []
      end

    # Extract per-device emit frequencies (seconds) in order, if available
    device_frequencies =
      if device_metadata && is_list(device_metadata) && length(device_metadata) > 0 do
        device_metadata
        |> Enum.map(fn device ->
          case device["frequency_seconds"] || device[:frequency_seconds] do
            freq when is_integer(freq) and freq > 0 -> freq
            _ -> nil
          end
        end)
      else
        []
      end

    payload =
      %{
        command: "set_device_count",
        count: count,
        timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
      }
      |> maybe_add_device_types(device_types)
      |> maybe_add_device_frequencies(device_frequencies)
      |> Jason.encode!()

    Logger.info(
      "Published set_device_count=#{count} with device_types (#{length(device_types)}) and device_frequencies (#{length(device_frequencies)}): #{inspect(device_types)} / #{inspect(device_frequencies)} to #{topic}"
    )

    publish(topic, payload, retain: true)
  end

  # Helper to optionally add device_types to payload if not empty
  defp maybe_add_device_types(payload, device_types) when length(device_types) > 0 do
    Map.put(payload, "device_types", device_types)
  end
  defp maybe_add_device_types(payload, _), do: payload

  # Helper to optionally add device_frequencies to payload if not empty
  defp maybe_add_device_frequencies(payload, device_frequencies)
       when is_list(device_frequencies) and length(device_frequencies) > 0 do
    Map.put(payload, "device_frequencies", device_frequencies)
  end

  defp maybe_add_device_frequencies(payload, _), do: payload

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
  Sends device metadata to the IoT simulator for a specific device (legacy - not used in Ellie's approach).
  Kept for backward compatibility but IoT Simulator now generates all metadata itself.
  """
  def send_device_metadata(_sim_id, _device_metadata) do
    # No-op: IoT Simulator generates all metadata itself in Ellie's approach
    :ok
  end

  @doc """
  Sends device metadata for multiple devices to the IoT simulator (legacy - not used in Ellie's approach).
  Kept for backward compatibility but IoT Simulator now generates all metadata itself.
  """
  def send_devices_metadata(_sim_id, _devices) do
    # No-op: IoT Simulator generates all metadata itself in Ellie's approach
    :ok
  end

  @doc """
  Sends a control message to a specific device in a simulation.
  The device should receive the message and send back an ACK.
  """
  def send_control_message(simulation_id, device_id, payload) do
    topic = TopicManager.device_control_topic(simulation_id, device_id)

    Logger.info("[MQTT Publisher] Sending control to device #{device_id} in simulation #{simulation_id}")
    Logger.info("[MQTT Publisher] Topic: #{topic}")
    Logger.info("[MQTT Publisher] Payload: #{inspect(payload)}")

    # Ensure payload is JSON encoded
    json_payload = case payload do
      p when is_binary(p) -> p
      p -> Jason.encode!(p)
    end

    Logger.info("[MQTT Publisher] Encoded JSON: #{json_payload}")

    result = publish(topic, json_payload, qos: 1)

    Logger.info("[MQTT Publisher] Publish result: #{inspect(result)}")
    result
  end

  def build_control_payload(:config_freq, seconds) do
    %{
      command: "config_freq",
      interval: seconds,
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  def build_control_payload(:on) do
    %{command: "on"}
  end

  def build_control_payload(:off) do
    %{command: "off"}
  end

  def build_control_payload(:reset) do
    %{
      command: "reset",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  # Retrieves the MQTT broker host name from environment variables or defaults
  defp mqtt_host do
    System.get_env("MQTT_HOST") || "mqtt-broker"
  end

  # Retrieves the MQTT broker port from environment variables or defaults
  defp mqtt_port do
    String.to_integer(System.get_env("MQTT_PORT") || "1883")
  end
end
