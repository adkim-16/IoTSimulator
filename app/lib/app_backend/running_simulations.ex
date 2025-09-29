defmodule AppBackend.RunningSimulations do
  @moduledoc """
  Manages which simulation is currently running for each user.
  Uses a simple in-memory ETS table to track running simulations.
  erlang term storage( stored in ram, in mem, fast access, but not persistent)
  """
  use GenServer
  require Logger

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  def init(_state) do
    # Create ETS table to store user_id -> simulation_id mapping
    #public means that the table is visible to all processes
    # set means that the table is a set of tuples, so we can only have one simulation per user
    :ets.new(:running_simulations, [:named_table, :public, :set])
    {:ok, %{}}
  end

  @doc """
  Sets a simulation as running for a user.
  """
  def set_running_simulation(user_id, simulation_id) do
    GenServer.call(__MODULE__, {:set_running, user_id, simulation_id})
  end

  @doc """
  Gets the currently running simulation ID for a user.
  """
  def get_running_simulation_id(user_id) do
    case :ets.lookup(:running_simulations, user_id) do
      [{^user_id, simulation_id}] -> simulation_id
      [] -> nil
    end
  end

  @doc """
  Stops the running simulation for a user.
  """
  def stop_running_simulation(user_id) do
    GenServer.call(__MODULE__, {:stop_running, user_id})
  end

  @doc """
  Checks if a simulation is currently running for a user.
  used for the use case when stopping a simulation, we need to check if the simulation is running
  """
  def is_simulation_running?(user_id, simulation_id) do
    get_running_simulation_id(user_id) == simulation_id
  end

  @doc """
  Gets all running simulations (for admin purposes).
  #right now will just return a list of tuples ( only has one sim per user), but we can add more functionality to it
  """
  def get_all_running_simulations do
    :ets.tab2list(:running_simulations)
  end

  # GenServer callbacks
  def handle_call({:set_running, user_id, simulation_id}, _from, state) do
    # Stop any existing running simulation for this user
    :ets.delete(:running_simulations, user_id)

    # Set new running simulation
    :ets.insert(:running_simulations, {user_id, simulation_id})

    Logger.info("User #{user_id} started simulation #{simulation_id}")
    {:reply, :ok, state}
  end

  def handle_call({:stop_running, user_id}, _from, state) do
    :ets.delete(:running_simulations, user_id)
    Logger.info("User #{user_id} stopped simulation")
    {:reply, :ok, state}
  end
end
