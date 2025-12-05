defmodule AppBackend.MQTT.TopicManagerTest do
  use ExUnit.Case, async: true

  alias AppBackend.MQTT.TopicManager

  describe "simulation_config_topic/1" do
    test "generates correct config topic for integer simulation_id" do
      assert TopicManager.simulation_config_topic(1) == "iot/control/config/1"
      assert TopicManager.simulation_config_topic(42) == "iot/control/config/42"
      assert TopicManager.simulation_config_topic(999) == "iot/control/config/999"
    end

    test "generates correct config topic for string simulation_id" do
      assert TopicManager.simulation_config_topic("1") == "iot/control/config/1"
      assert TopicManager.simulation_config_topic("test") == "iot/control/config/test"
    end
  end

  describe "simulation_config_status_topic/1" do
    test "generates correct config status topic for integer simulation_id" do
      assert TopicManager.simulation_config_status_topic(1) == "iot/status/config/1"
      assert TopicManager.simulation_config_status_topic(100) == "iot/status/config/100"
    end

    test "generates correct config status topic for string simulation_id" do
      assert TopicManager.simulation_config_status_topic("5") == "iot/status/config/5"
      assert TopicManager.simulation_config_status_topic("abc") == "iot/status/config/abc"
    end
  end

  describe "simulation_data_topic/1" do
    test "generates correct data topic for integer simulation_id" do
      assert TopicManager.simulation_data_topic(1) == "iot/devices/1"
      assert TopicManager.simulation_data_topic(50) == "iot/devices/50"
    end

    test "generates correct data topic for string simulation_id" do
      assert TopicManager.simulation_data_topic("10") == "iot/devices/10"
      assert TopicManager.simulation_data_topic("xyz") == "iot/devices/xyz"
    end
  end

  describe "device_metadata_topic/2" do
    test "generates correct metadata topic" do
      topic = TopicManager.device_metadata_topic(100, "device_1")
      assert topic == "simulations/100/devices/device_1/metadata"
    end

    test "handles different device IDs" do
      topic = TopicManager.device_metadata_topic(200, "sensor_5")
      assert String.contains?(topic, "sensor_5")
      assert String.contains?(topic, "200")
    end

    test "handles integer simulation ID" do
      topic = TopicManager.device_metadata_topic(123, "device_1")
      assert topic == "simulations/123/devices/device_1/metadata"
    end
  end

  describe "device_metadata_topic_pattern/0" do
    test "returns correct topic pattern" do
      pattern = TopicManager.device_metadata_topic_pattern()
      assert pattern == "simulations/+/devices/+/metadata"
    end

    test "pattern contains wildcards" do
      pattern = TopicManager.device_metadata_topic_pattern()
      assert String.contains?(pattern, "+")
    end
  end

  describe "edge cases" do
    test "handles zero simulation_id" do
      assert TopicManager.simulation_config_topic(0) == "iot/control/config/0"
      assert TopicManager.simulation_config_status_topic(0) == "iot/status/config/0"
      assert TopicManager.simulation_data_topic(0) == "iot/devices/0"
    end

    test "handles negative simulation_id" do
      assert TopicManager.simulation_config_topic(-1) == "iot/control/config/-1"
    end

    test "handles empty string simulation_id" do
      assert TopicManager.simulation_config_topic("") == "iot/control/config/"
    end
  end
end
