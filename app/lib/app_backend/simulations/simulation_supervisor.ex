defmodule AppBackend.Simulations.SimulationSupervisor do
  @moduledoc """
  Supervisor for managing SimulationState GenServers.
  """

  use DynamicSupervisor
  require Logger

  alias AppBackend.Simulations.{SimulationState, SimulationRegistry}

  def start_link(init_arg) do
    DynamicSupervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  def start_simulation(simulation_id) do
    Logger.info("[SimulationSupervisor] Starting simulation #{simulation_id}")
    spec = {SimulationState, simulation_id}
    DynamicSupervisor.start_child(__MODULE__, spec)
  end

  def stop_simulation(simulation_id) do
    Logger.info("[SimulationSupervisor] Stopping simulation #{simulation_id}")
    # Normalize simulation_id to integer for Registry lookup
    sim_id =
      if is_binary(simulation_id), do: String.to_integer(simulation_id), else: simulation_id

    case Registry.lookup(SimulationRegistry, sim_id) do
      [{pid, _}] -> DynamicSupervisor.terminate_child(__MODULE__, pid)
      [] -> :ok
    end
  end

  @impl true
  def init(_init_arg) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end
end
