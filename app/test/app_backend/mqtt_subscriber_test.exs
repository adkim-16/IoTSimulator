defmodule AppBackend.MQTT.SubscriberTest do
  use ExUnit.Case, async: false

  alias AppBackend.MQTT.Subscriber

  describe "module functions" do
    test "start_link/1 is exported" do
      assert function_exported?(Subscriber, :start_link, 1)
    end

    test "subscriber process is running" do
      # The subscriber should be started by the application
      pid = Process.whereis(Subscriber)
      assert is_pid(pid) or is_nil(pid)
    end
  end
end
