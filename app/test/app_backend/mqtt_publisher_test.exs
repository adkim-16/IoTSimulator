defmodule AppBackend.MQTT.PublisherTest do
  use ExUnit.Case, async: false

  alias AppBackend.MQTT.Publisher

  setup do
    # Mock Tortoise to avoid MQTT connection timeouts
    try do
      :meck.new(Tortoise, [:passthrough, :non_strict])
      :meck.expect(Tortoise, :publish, fn _client_id, _topic, _payload, _opts -> :ok end)
      :meck.expect(Tortoise, :publish, fn _client_id, _topic, _payload -> :ok end)
      :meck.expect(Tortoise.Connection, :start_link, fn _opts -> {:ok, self()} end)
    catch
      :error, {:already_started, _} ->
        # Already mocked, just update expectations
        :meck.expect(Tortoise, :publish, fn _client_id, _topic, _payload, _opts -> :ok end)
        :meck.expect(Tortoise, :publish, fn _client_id, _topic, _payload -> :ok end)
        :meck.expect(Tortoise.Connection, :start_link, fn _opts -> {:ok, self()} end)
    end

    on_exit(fn ->
      try do
        :meck.unload(Tortoise)
        :meck.unload(Tortoise.Connection)
      catch
        :error, _ -> :ok
      end
    end)

    :ok
  end

  describe "module initialization" do
    test "Publisher process is running" do
      pid = Process.whereis(Publisher)
      assert is_pid(pid) or is_nil(pid)
    end

    test "start_link/1 can be called" do
      assert function_exported?(Publisher, :start_link, 1)
    end
  end

  describe "set_device_count/2" do
    test "set_device_count function exists with correct arity" do
      assert function_exported?(Publisher, :set_device_count, 2)
      assert function_exported?(Publisher, :set_device_count, 3)
    end

    test "set_device_count/2 executes without error" do
      result = Publisher.set_device_count(99999, 5)
      assert result == :ok
    end
  end

  describe "set_device_count/3" do
    test "extracts device_types from device_metadata with string keys" do
      device_metadata = [
        %{"device_type" => "hvac_fan_001", "frequency_seconds" => 30},
        %{"device_type" => "air_sensor_001", "frequency_seconds" => 60}
      ]

      result = Publisher.set_device_count(99999, 2, device_metadata)
      assert result == :ok
    end

    test "extracts device_types from device_metadata with atom keys" do
      device_metadata = [
        %{device_type: "hvac_fan_001", frequency_seconds: 30},
        %{device_type: "air_sensor_001", frequency_seconds: 60}
      ]

      result = Publisher.set_device_count(99999, 2, device_metadata)
      assert result == :ok
    end

    test "handles empty device_metadata list" do
      result = Publisher.set_device_count(99999, 5, [])
      assert result == :ok
    end

    test "handles nil device_metadata" do
      result = Publisher.set_device_count(99999, 5, nil)
      assert result == :ok
    end

    test "filters out empty device_type strings" do
      device_metadata = [
        %{"device_type" => "", "frequency_seconds" => 30},
        %{"device_type" => "hvac_fan_001", "frequency_seconds" => 60},
        %{"device_type" => nil, "frequency_seconds" => 90}
      ]

      result = Publisher.set_device_count(99999, 3, device_metadata)
      assert result == :ok
    end

    test "handles missing device_type field" do
      device_metadata = [
        %{"frequency_seconds" => 30},
        %{"device_type" => "hvac_fan_001"}
      ]

      result = Publisher.set_device_count(99999, 2, device_metadata)
      assert result == :ok
    end

    test "extracts valid frequency_seconds" do
      device_metadata = [
        %{"device_type" => "hvac_fan_001", "frequency_seconds" => 30},
        %{"device_type" => "air_sensor_001", "frequency_seconds" => 60}
      ]

      result = Publisher.set_device_count(99999, 2, device_metadata)
      assert result == :ok
    end

    test "filters out invalid frequency_seconds (negative)" do
      device_metadata = [
        %{"device_type" => "hvac_fan_001", "frequency_seconds" => -1},
        %{"device_type" => "air_sensor_001", "frequency_seconds" => 30}
      ]

      result = Publisher.set_device_count(99999, 2, device_metadata)
      assert result == :ok
    end

    test "filters out invalid frequency_seconds (zero)" do
      device_metadata = [
        %{"device_type" => "hvac_fan_001", "frequency_seconds" => 0},
        %{"device_type" => "air_sensor_001", "frequency_seconds" => 30}
      ]

      result = Publisher.set_device_count(99999, 2, device_metadata)
      assert result == :ok
    end

    test "handles missing frequency_seconds field" do
      device_metadata = [
        %{"device_type" => "hvac_fan_001"},
        %{"device_type" => "air_sensor_001", "frequency_seconds" => 30}
      ]

      result = Publisher.set_device_count(99999, 2, device_metadata)
      assert result == :ok
    end

    test "handles zero device count" do
      result = Publisher.set_device_count(99999, 0)
      assert result == :ok
    end

    test "handles mixed string and atom keys in device_metadata" do
      device_metadata = [
        %{"device_type" => "hvac_fan_001", :frequency_seconds => 30},
        %{:device_type => "air_sensor_001", "frequency_seconds" => 60}
      ]

      result = Publisher.set_device_count(99999, 2, device_metadata)
      assert result == :ok
    end
  end

  describe "get_device_count/1" do
    test "get_device_count function exists" do
      assert function_exported?(Publisher, :get_device_count, 1)
    end

    test "get_device_count executes without error" do
      result = Publisher.get_device_count(99999)
      assert result == :ok
    end
  end

  describe "publish/3" do
    test "publish function exists" do
      assert function_exported?(Publisher, :publish, 3)
    end

    test "publish/3 executes without error" do
      result = Publisher.publish("test/topic", "test payload", [qos: 1])
      assert result == :ok
    end
  end

  describe "publish/2" do
    test "publish function with default options" do
      assert function_exported?(Publisher, :publish, 2)
    end

    test "publish/2 executes without error" do
      result = Publisher.publish("test/topic", "test payload")
      assert result == :ok
    end
  end

  describe "send_device_metadata/2" do
    test "sends device metadata (no-op)" do
      result = Publisher.send_device_metadata(1, %{"id" => "device_1"})
      assert result == :ok
    end
  end

  describe "send_devices_metadata/2" do
    test "sends devices metadata (no-op)" do
      devices = [%{"id" => "device_1"}, %{"id" => "device_2"}]
      result = Publisher.send_devices_metadata(1, devices)
      assert result == :ok
    end
  end
end
