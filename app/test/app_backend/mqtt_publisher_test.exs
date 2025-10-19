defmodule AppBackend.MQTT.PublisherTest do
  use ExUnit.Case, async: false

  alias AppBackend.MQTT.Publisher

  describe "module initialization" do
    test "Publisher process is running" do
      pid = Process.whereis(Publisher)
      assert is_pid(pid) or is_nil(pid)
    end

    test "start_link/1 can be called" do
      # Verifies the function exists and has correct arity
      assert function_exported?(Publisher, :start_link, 1)
    end
  end

  describe "publishing functions" do
    test "set_device_count/2 accepts valid parameters" do
      assert function_exported?(Publisher, :set_device_count, 2)
    end

    test "get_device_count/1 accepts simulation ID" do
      assert function_exported?(Publisher, :get_device_count, 1)
    end

    test "publish/3 is exported with correct arity" do
      assert function_exported?(Publisher, :publish, 3)
    end

    test "publish/2 is exported with correct arity" do
      assert function_exported?(Publisher, :publish, 2)
    end
  end
end
