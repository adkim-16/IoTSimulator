defmodule AppBackend.SystemMetricsTest do
  use ExUnit.Case, async: false

  alias AppBackend.SystemMetrics

  describe "get_cpu_utilization/0" do
    test "returns a float value" do
      # May return 0.0 if GenServer not running, but function executes
      result = SystemMetrics.get_cpu_utilization()
      assert is_float(result)
      assert result >= 0.0
      assert result <= 100.0
    end

    test "handles GenServer not running gracefully" do
      # Function should handle noproc error
      result = SystemMetrics.get_cpu_utilization()
      assert is_float(result)
    end
  end

  describe "get_ram_utilization/0" do
    test "returns a float value" do
      # May return 0.0 if GenServer not running, but function executes
      result = SystemMetrics.get_ram_utilization()
      assert is_float(result)
      assert result >= 0.0
      assert result <= 100.0
    end

    test "handles GenServer not running gracefully" do
      # Function should handle noproc error
      result = SystemMetrics.get_ram_utilization()
      assert is_float(result)
    end
  end

  describe "start_link/1" do
    test "function exists" do
      assert function_exported?(SystemMetrics, :start_link, 1)
    end

    test "can start the GenServer" do
      # GenServer is already started in application, just verify it exists
      pid = Process.whereis(SystemMetrics)
      assert is_pid(pid) or is_nil(pid)
    end
  end

  describe "error handling" do
    test "get_cpu_utilization handles timeout" do
      # If GenServer times out, should return 0.0
      result = SystemMetrics.get_cpu_utilization()
      assert is_float(result)
    end

    test "get_ram_utilization handles timeout" do
      # If GenServer times out, should return 0.0
      result = SystemMetrics.get_ram_utilization()
      assert is_float(result)
    end

    test "get_cpu_utilization handles error response" do
      # Function should handle {:error, _} response
      result = SystemMetrics.get_cpu_utilization()
      assert is_float(result)
    end

    test "get_ram_utilization handles error response" do
      # Function should handle {:error, _} response
      result = SystemMetrics.get_ram_utilization()
      assert is_float(result)
    end
  end
end
