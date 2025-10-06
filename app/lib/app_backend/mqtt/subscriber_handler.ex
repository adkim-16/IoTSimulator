defmodule AppBackend.MQTT.SubscriberHandler do
  @moduledoc """
  Handles MQTT status messages from IoT simulations,
  supporting dynamic simulation IDs in topics.
  """

  @behaviour Tortoise.Handler
  require Logger

  @doc """
  Initializes the MQTT subscriber handler with given options
  """
  @impl true
  def init(opts) do
    Logger.info("[MQTT Subscriber Handler] Initialized with opts: #{inspect(opts)}")
    {:ok, %{}}
  end

  @doc """
  Handles the incoming simulation configuration
  """
  @impl true
  def handle_message(["iot", "status", "config", simulation_id], payload, state) do
    Logger.info("[MQTT Subscriber] Received status message from simulation_#{simulation_id}: #{payload}")

    case Jason.decode(payload) do
      {:ok, %{"current_count" => count, "status" => "updated"}} ->
        Logger.info("Device count updated to: #{count}")

        Phoenix.PubSub.broadcast(
          AppBackend.PubSub,
          "device_updates:#{simulation_id}",
          {:device_count_updated, simulation_id, count}
        )

      {:ok, %{"current_count" => count}} ->
        Logger.info("Device count received: #{count}")

        Phoenix.PubSub.broadcast(
          AppBackend.PubSub,
          "device_updates:#{simulation_id}",
          {:device_count_updated, simulation_id, count}
        )

      {:ok, data} ->
        Logger.warning("Unknown status message format: #{inspect(data)}")

      {:error, _} ->
        Logger.error("Failed to parse status message: #{payload}")
    end

    {:ok, state}
  end

  @doc """
  Handles incoming telemetry data from devices in simulations
  """
  @impl true
  def handle_message(["iot", "devices", simulation_id], payload, state) do
    Logger.info("[MQTT Subscriber] Telemetry from simulation_#{simulation_id}: #{payload}")

    entry =
      case Jason.decode(payload) do
        {:ok, map} when is_map(map) ->
          ensure_device_entry_format(map)

        _ ->
          %{
            "id" => "unknown",
            "value" => payload,
            "timestamp" => System.system_time(:millisecond)
          }
      end

    # Attach simulation_id to the entry for filtering
    entry = Map.put(entry, "simulation_id", simulation_id)

    Logger.info("[MQTT Subscriber] Broadcasting device status in simulation_#{simulation_id}: #{inspect(entry)}")

    Phoenix.PubSub.broadcast(
      AppBackend.PubSub,
      "device_updates:#{simulation_id}",
      {:device_status_append, entry}
    )
    Phoenix.PubSub.broadcast(
      AppBackend.PubSub,
      "device_updates:#{simulation_id}",
      {:device_value_append, entry}
    )

    {:ok, state}
  end

  @doc """
  Fallback handler for other topics
  """
  @impl true
  def handle_message(topic, payload, state) do
    Logger.info("[MQTT Subscriber] Received message on topic #{inspect(topic)}: #{payload}")
    {:ok, state}
  end

  @doc """
  Handles connection status changes
  """
  @impl true
  def connection(status, state) do
    Logger.info("[MQTT Subscriber] Connection status: #{inspect(status)}")
    {:ok, state}
  end

  @doc """
  Handles subscription acknowledgments
  """
  @impl true
  def subscription(status, topic_filter, state) do
    Logger.info(
      "[MQTT Subscriber] Subscription status: #{inspect(status)} for topic: #{inspect(topic_filter)}"
    )

    {:ok, state}
  end

  @doc """
  Handles unsubscription acknowledgments
  """
  @impl true
  def terminate(reason, state) do
    Logger.info("[MQTT Subscriber] Terminating due to: #{inspect(reason)}")
    {:ok, state}
  end

  @doc """
  Helper to ensure device entry has proper format
  """
  defp ensure_device_entry_format(map) do
    id = map["id"] || map[:id] || "unknown"
    value = map["value"] || map[:value] || "unknown"

    %{
      "id" => to_string(id),
      "value" => to_string(value),
      "timestamp" => System.system_time(:millisecond)
    }
    |> Map.merge(map)
  end
end
