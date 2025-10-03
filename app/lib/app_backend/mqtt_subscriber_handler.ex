defmodule AppBackend.MQTTSubscriberHandler do
  @moduledoc """
  Handles MQTT status messages from IoT simulation
  """

  @behaviour Tortoise.Handler
  require Logger

  @impl true
  def init(opts) do
    Logger.info("[MQTT Subscriber Handler] Initialized with opts: #{inspect(opts)}")
    {:ok, %{}}
  end

  @impl true
  def handle_message(["iot", "status", "device_count"], payload, state) do
    Logger.info("[MQTT Subscriber] Received status message: #{payload}")

    case Jason.decode(payload) do
      {:ok, %{"current_count" => count, "status" => "updated"}} ->
        Logger.info("Device count updated to: #{count}")
        Phoenix.PubSub.broadcast(AppBackend.PubSub, "device_updates", {:device_count_updated, count})

      {:ok, %{"current_count" => count}} ->
        Logger.info("Device count received: #{count}")
        Phoenix.PubSub.broadcast(AppBackend.PubSub, "device_updates", {:device_count_updated, count})

      {:ok, data} ->
        Logger.warning("Unknown status message format: #{inspect(data)}")

      {:error, _} ->
        Logger.error("Failed to parse status message: #{payload}")
    end

    {:ok, state}
  end

  @impl true
  def handle_message(["iot", "devices"], payload, state) do
    Logger.info("[MQTT Subscriber] Telemetry: #{payload}")

    entry =
      case Jason.decode(payload) do
        {:ok, map} when is_map(map) ->
          # Ensure the entry has proper format with id and value
          ensure_device_entry_format(map)
        _ ->
          %{"id" => "unknown", "value" => payload, "timestamp" => System.system_time(:millisecond)}
      end

    Logger.info("[MQTT Subscriber] Broadcasting device status: #{inspect(entry)}")
    Phoenix.PubSub.broadcast(AppBackend.PubSub, "device_updates", {:device_status_append, entry})
    Phoenix.PubSub.broadcast(AppBackend.PubSub, "device_updates", {:device_value_append, entry})
    {:ok, state}
  end

  @impl true
  def handle_message(topic, payload, state) do
    Logger.info("[MQTT Subscriber] Received message on topic #{inspect(topic)}: #{payload}")
    {:ok, state}
  end

  @impl true
  def connection(status, state) do
    Logger.info("[MQTT Subscriber] Connection status: #{inspect(status)}")
    {:ok, state}
  end

  @impl true
  def subscription(status, topic_filter, state) do
    Logger.info(
      "[MQTT Subscriber] Subscription status: #{inspect(status)} for topic: #{inspect(topic_filter)}"
    )
    {:ok, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("[MQTT Subscriber] Terminating due to: #{inspect(reason)}")
    {:ok, state}
  end

  # Helper function to ensure device entry has proper format
  defp ensure_device_entry_format(map) do
    # Ensure we have id and value fields
    id = map["id"] || map[:id] || "unknown"
    value = map["value"] || map[:value] || "unknown"

    %{
      "id" => to_string(id),
      "value" => to_string(value),
      "timestamp" => System.system_time(:millisecond)
    }
    |> Map.merge(map)  # Keep any additional fields from the original map
  end
end
