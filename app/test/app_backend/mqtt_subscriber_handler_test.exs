defmodule AppBackend.MQTT.SubscriberHandlerTest do
  use ExUnit.Case, async: true

  alias AppBackend.MQTT.SubscriberHandler

  describe "init/1" do
    test "initializes with empty state" do
      assert {:ok, %{}} = SubscriberHandler.init([])
    end

    test "initializes with provided opts" do
      opts = [some: :option]
      assert {:ok, %{}} = SubscriberHandler.init(opts)
    end
  end

  describe "handle_message/3 - config status messages" do
    test "handles valid status message with device count" do
      topic = ["iot", "status", "config", "simulation_1"]
      payload = Jason.encode!(%{"current_count" => 15})
      state = %{}

      # Just verify it doesn't crash
      assert {:ok, ^state} = SubscriberHandler.handle_message(topic, payload, state)
    end

    test "handles status message with updated flag" do
      topic = ["iot", "status", "config", "simulation_2"]
      payload = Jason.encode!(%{"current_count" => 20, "status" => "updated"})
      state = %{}

      assert {:ok, ^state} = SubscriberHandler.handle_message(topic, payload, state)
    end

    test "handles invalid JSON in status message" do
      topic = ["iot", "status", "config", "simulation_3"]
      payload = "invalid json {{"
      state = %{}

      # Should not crash, just log error
      assert {:ok, ^state} = SubscriberHandler.handle_message(topic, payload, state)
    end

    test "handles unknown status message format" do
      topic = ["iot", "status", "config", "simulation_4"]
      payload = Jason.encode!(%{"unknown_field" => "value"})
      state = %{}

      # Should handle gracefully
      assert {:ok, ^state} = SubscriberHandler.handle_message(topic, payload, state)
    end
  end

  describe "handle_message/3 - device telemetry messages" do
    test "handles valid device telemetry" do
      topic = ["iot", "devices", "simulation_5"]

      payload =
        Jason.encode!(%{
          "id" => "device_001",
          "value" => 42.5,
          "timestamp" => 1_234_567_890
        })

      state = %{}

      # Just verify it doesn't crash
      assert {:ok, ^state} = SubscriberHandler.handle_message(topic, payload, state)
    end

    test "handles device message with missing fields" do
      topic = ["iot", "devices", "simulation_6"]
      payload = Jason.encode!(%{"id" => "device_002"})
      state = %{}

      assert {:ok, ^state} = SubscriberHandler.handle_message(topic, payload, state)
    end

    test "handles invalid JSON in device message" do
      topic = ["iot", "devices", "simulation_7"]
      payload = "not valid json"
      state = %{}

      # Should not crash
      assert {:ok, ^state} = SubscriberHandler.handle_message(topic, payload, state)
    end
  end

  describe "handle_message/3 - device metadata messages" do
    test "handles valid device metadata" do
      topic = ["simulations", "sim_1", "devices", "device_1", "metadata"]
      payload = Jason.encode!(%{"location" => "room1", "status" => "online", "battery" => "80%"})
      state = %{}

      assert {:ok, ^state} = SubscriberHandler.handle_message(topic, payload, state)
    end

    test "handles metadata with atom keys" do
      topic = ["simulations", "sim_2", "devices", "device_2", "metadata"]
      payload = Jason.encode!(%{location: "room2", status: "offline"})
      state = %{}

      assert {:ok, ^state} = SubscriberHandler.handle_message(topic, payload, state)
    end

    test "handles invalid JSON in metadata message" do
      topic = ["simulations", "sim_3", "devices", "device_3", "metadata"]
      payload = "invalid json"
      state = %{}

      assert {:ok, ^state} = SubscriberHandler.handle_message(topic, payload, state)
    end

    test "handles empty metadata payload" do
      topic = ["simulations", "sim_4", "devices", "device_4", "metadata"]
      payload = Jason.encode!(%{})
      state = %{}

      assert {:ok, ^state} = SubscriberHandler.handle_message(topic, payload, state)
    end
  end

  describe "handle_message/3 - unknown topics" do
    test "handles unknown topic gracefully" do
      topic = ["unknown", "topic"]
      payload = "some payload"
      state = %{}

      assert {:ok, ^state} = SubscriberHandler.handle_message(topic, payload, state)
    end

    test "handles empty topic" do
      topic = []
      payload = "payload"
      state = %{}

      assert {:ok, ^state} = SubscriberHandler.handle_message(topic, payload, state)
    end
  end

  describe "connection/2" do
    test "handles connection status :up" do
      state = %{}
      assert {:ok, ^state} = SubscriberHandler.connection(:up, state)
    end

    test "handles connection status :down" do
      state = %{}
      assert {:ok, ^state} = SubscriberHandler.connection(:down, state)
    end
  end

  describe "subscription/3" do
    test "handles subscription success" do
      state = %{}
      topic = "iot/devices/#"
      assert {:ok, ^state} = SubscriberHandler.subscription(:up, topic, state)
    end

    test "handles subscription failure" do
      state = %{}
      topic = "iot/invalid/#"
      assert {:ok, ^state} = SubscriberHandler.subscription(:down, topic, state)
    end
  end

  describe "terminate/2" do
    test "handles termination" do
      state = %{}
      reason = :normal
      assert {:ok, ^state} = SubscriberHandler.terminate(reason, state)
    end

    test "handles abnormal termination" do
      state = %{}
      reason = {:error, :connection_lost}
      assert {:ok, ^state} = SubscriberHandler.terminate(reason, state)
    end
  end
end
