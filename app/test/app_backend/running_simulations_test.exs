defmodule AppBackend.RunningSimulationsTest do
  use ExUnit.Case, async: true

  alias AppBackend.RunningSimulations

  setup do
    case Process.whereis(RunningSimulations) do
      nil -> _ = start_supervised(RunningSimulations)
      _pid -> :ok
    end
    # Ensure a clean table for each test
    if :ets.whereis(:running_simulations) != :undefined do
      :ets.delete_all_objects(:running_simulations)
    end
    :ok
  end

  test "start_link initializes ETS table" do
    assert :ets.info(:running_simulations)[:name] == :running_simulations
  end

  test "set_running_simulation sets and replaces entries" do
    assert :ok == RunningSimulations.set_running_simulation(1, 100)
    assert RunningSimulations.get_running_simulation_id(1) == 100

    assert :ok == RunningSimulations.set_running_simulation(1, 200)
    assert RunningSimulations.get_running_simulation_id(1) == 200
  end

  test "get_running_simulation_id returns nil when none set" do
    assert RunningSimulations.get_running_simulation_id(999) == nil
  end

  test "stop_running_simulation removes entry and is idempotent" do
    assert :ok == RunningSimulations.set_running_simulation(2, 300)
    assert RunningSimulations.get_running_simulation_id(2) == 300

    assert :ok == RunningSimulations.stop_running_simulation(2)
    assert RunningSimulations.get_running_simulation_id(2) == nil

    # idempotent
    assert :ok == RunningSimulations.stop_running_simulation(2)
    assert RunningSimulations.get_running_simulation_id(2) == nil
  end

  test "is_simulation_running? true/false cases" do
    assert :ok == RunningSimulations.set_running_simulation(3, 400)
    assert RunningSimulations.is_simulation_running?(3, 400) == true
    assert RunningSimulations.is_simulation_running?(3, 401) == false
  end

  test "get_all_running_simulations returns all tuples and reflects updates" do
    assert RunningSimulations.get_all_running_simulations() == []

    assert :ok == RunningSimulations.set_running_simulation(10, 1000)
    assert :ok == RunningSimulations.set_running_simulation(11, 1100)

    all = RunningSimulations.get_all_running_simulations()
    assert {10, 1000} in all
    assert {11, 1100} in all

    # Replace one
    assert :ok == RunningSimulations.set_running_simulation(10, 2000)
    all2 = RunningSimulations.get_all_running_simulations()
    refute {10, 1000} in all2
    assert {10, 2000} in all2
    assert {11, 1100} in all2
  end

  test "independent entries per user" do
    assert :ok == RunningSimulations.set_running_simulation(20, 1)
    assert :ok == RunningSimulations.set_running_simulation(21, 2)

    assert RunningSimulations.get_running_simulation_id(20) == 1
    assert RunningSimulations.get_running_simulation_id(21) == 2
  end
end
