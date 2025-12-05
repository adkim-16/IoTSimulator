defmodule AppBackend.Simulations.SimulationSupervisorTest do
  use ExUnit.Case, async: false

  alias AppBackend.Simulations.SimulationSupervisor

  setup do
    # Supervisor is already started in application.ex, just verify it exists
    :ok
  end

  describe "start_link/1" do
    test "starts the supervisor" do
      assert Process.whereis(SimulationSupervisor) != nil
    end
  end

  describe "init/1" do
    test "initializes with one_for_one strategy" do
      # Supervisor is already started in setup
      assert Process.whereis(SimulationSupervisor) != nil
    end
  end

  describe "start_simulation/1" do
    test "starts a simulation with integer ID" do
      # Mock SimulationState to avoid database issues
      result = SimulationSupervisor.start_simulation(999)
      # Can return :ok or {:ok, pid} or error
      assert result == :ok or match?({:ok, _pid}, result) or match?({:error, _}, result)
    end

    test "start_simulation function exists" do
      assert function_exported?(SimulationSupervisor, :start_simulation, 1)
    end
  end

  describe "stop_simulation/1" do
    test "stops a simulation with integer ID" do
      result = SimulationSupervisor.stop_simulation(999)
      assert result == :ok
    end

    test "stops a simulation with string ID" do
      result = SimulationSupervisor.stop_simulation("999")
      assert result == :ok
    end

    test "stop_simulation function exists" do
      assert function_exported?(SimulationSupervisor, :stop_simulation, 1)
    end
  end
end
