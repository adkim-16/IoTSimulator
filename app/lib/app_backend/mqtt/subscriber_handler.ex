defmodule AppBackend.MQTT.SubscriberHandler do
  @moduledoc """
  Handles MQTT status messages from IoT simulations,
  supporting dynamic simulation IDs in topics.
  """

  @behaviour Tortoise.Handler
  require Logger

  # Initializes the MQTT subscriber handler with given options
  @impl true
  def init(opts) do
    Logger.info("[MQTT Subscriber Handler] Initialized with opts: #{inspect(opts)}")
    {:ok, %{}}
  end

  # Handles the incoming simulation configuration
  @impl true
  def handle_message(["iot", "status", "config", simulation_id], payload, state) do
    Logger.info(
      "[MQTT Subscriber] Received status message from simulation_#{simulation_id}: #{payload}"
    )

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

  # Handles incoming telemetry data from devices in simulations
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
            "value" => "",
            "timestamp" => System.system_time(:millisecond)
          }
      end

    # Attach simulation_id to the entry for filtering
    entry = Map.put(entry, "simulation_id", simulation_id)

    Logger.info(
      "[MQTT Subscriber] Broadcasting device status in simulation_#{simulation_id}: #{inspect(entry)}"
    )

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

  # Handles device metadata from IoT Simulator (Ellie's approach)
  # Topic: simulations/{sim_id}/devices/{device_id}/metadata
  @impl true
  def handle_message(["simulations", simulation_id, "devices", device_id, "metadata"], payload, state) do
    Logger.info("[MQTT Subscriber] Device metadata from simulation_#{simulation_id}, device_#{device_id}: #{payload}")

    entry =
      case Jason.decode(payload) do
        {:ok, map} when is_map(map) ->
          # Convert all keys to strings and ensure proper format
          Enum.map(map, fn {k, v} -> {to_string(k), v} end)
          |> Enum.into(%{})
          |> Map.put("simulation_id", simulation_id)
          |> Map.put("id", device_id)

        _ ->
          %{
            "id" => device_id,
            "simulation_id" => simulation_id,
            "event" => "device_metadata",
            "location" => "",
            "status" => "",
            "battery" => "",
            "frequency" => "",
            "device_type" => "",
            "unit" => ""
          }
      end

    Logger.info(
      "[MQTT Subscriber] Broadcasting device metadata for simulation_#{simulation_id}, device_#{device_id}: #{inspect(entry)}"
    )

    # Broadcast as device_value_append to device_updates topic (SimulationState subscribes to this)
    Phoenix.PubSub.broadcast(
      AppBackend.PubSub,
      "device_updates:#{simulation_id}",
      {:device_value_append, entry}
    )

    {:ok, state}
  end

  # Handles control ACK messages from IoT Simulator
  # Topic: simulations/{sim_id}/devices/{device_id}/control_ack
  @impl true
  def handle_message(["simulations", simulation_id, "devices", device_id, "control_ack"], payload, state) do
    Logger.info("[MQTT Subscriber] Control ACK from simulation_#{simulation_id}, device_#{device_id}: #{payload}")

    case Jason.decode(payload) do
      {:ok, ack_data} ->
        # Broadcast control ACK to device_updates topic so LiveView can handle it
        Phoenix.PubSub.broadcast(
          AppBackend.PubSub,
          "device_updates:#{simulation_id}",
          {:device_control_ack, device_id, ack_data}
        )

        Logger.info("[MQTT Subscriber] Broadcasted control ACK for device #{device_id}")

      {:error, reason} ->
        Logger.error("[MQTT Subscriber] Failed to parse control ACK: #{inspect(reason)}")
    end

    {:ok, state}
  end

  # Fallback handler for other topics
  @impl true
  def handle_message(topic, payload, state) do
    Logger.info("[MQTT Subscriber] Received message on topic #{inspect(topic)}: #{payload}")
    {:ok, state}
  end

  # Handles connection status changes
  @impl true
  def connection(status, state) do
    Logger.info("[MQTT Subscriber] Connection status: #{inspect(status)}")
    {:ok, state}
  end

  # Handles subscription acknowledgments
  @impl true
  def subscription(status, topic_filter, state) do
    Logger.info(
      "[MQTT Subscriber] Subscription status: #{inspect(status)} for topic: #{inspect(topic_filter)}"
    )

    {:ok, state}
  end

  # Handles unsubscription acknowledgments
  @impl true
  def terminate(reason, state) do
    Logger.info("[MQTT Subscriber] Terminating due to: #{inspect(reason)}")
    {:ok, state}
  end

  # Helper to ensure device entry has proper format
  defp ensure_device_entry_format(map) do
    id = map["id"] || map[:id] || "unknown"
    # Value should be empty string if not provided, not "unknown"
    value = case map["value"] || map[:value] do
      nil -> ""
      v -> to_string(v)
    end

    %{
      "id" => to_string(id),
      "value" => value,
      "timestamp" => System.system_time(:millisecond)
    }
    |> Map.merge(map)
  end
end
