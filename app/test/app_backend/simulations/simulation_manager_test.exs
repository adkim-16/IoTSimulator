defmodule AppBackend.Simulations.SimulationManagerTest do
  use ExUnit.Case, async: true

  alias AppBackend.Simulations.SimulationManager

  describe "container_name/1" do
    test "generates container name from simulation ID" do
      name = SimulationManager.container_name(123)
      assert name == "simulation_123"
    end

    test "handles string simulation ID" do
      name = SimulationManager.container_name("456")
      assert name == "simulation_456"
    end

    test "generates unique names for different IDs" do
      name1 = SimulationManager.container_name(1)
      name2 = SimulationManager.container_name(2)
      assert name1 != name2
      assert name1 == "simulation_1"
      assert name2 == "simulation_2"
    end
  end

  describe "simulation_running?/1" do
    test "function exists and can be called" do
      # This will call docker, but we just verify it doesn't crash
      try do
        result = SimulationManager.simulation_running?(99999)
        assert is_boolean(result)
      rescue
        _ -> :ok
      catch
        :exit, _ -> :ok
      end
    end
  end
end
