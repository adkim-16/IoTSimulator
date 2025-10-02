defmodule AppBackend.Simulations do
  @moduledoc """
    The Simulations context for managing simulation state.
  """

  import Ecto.Query, warn: false

  alias AppBackend.Repo
  alias AppBackend.Simulations.Simulation
  alias AppBackend.DockerManager

  @doc """
    Starts a simulation (if not already running).
  """
  def start_simulation(simulation_id) do
    if DockerManager.is_simulation_running?(simulation_id) do
      {:error, :already_running}
    else
      DockerManager.start_simulation_container(simulation_id)
    end
  end

  @doc """
    Stops a simulation (if it's running).
  """
  def stop_simulation(simulation_id) do
    if DockerManager.is_simulation_running?(simulation_id) do
      DockerManager.stop_simulation_container(simulation_id)
    else
      {:error, :not_running}
    end
  end

  @doc """
    Gets all simulations for a user.
  """
  def list_simulations() do
    Repo.all(Simulation)
  end

  @doc """
    Gets a specific simulation by ID for a user.
  """
  def get_simulation(simulation_id) do
    Repo.get_by(Simulation, id: simulation_id)
  end

  @doc """
    Creates a new simulation.
  """
  def create_simulation(attrs) do
    %Simulation{}
    |> Simulation.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
    Updates a simulation.
  """
  def update_simulation(simulation_id, attrs) do
    case get_simulation(simulation_id) do
      nil -> {:error, :not_found}
      simulation ->
        simulation
        |> Simulation.changeset(attrs)
        |> Repo.update()
    end
  end

  @doc """
    Deletes a simulation.
  """
  def delete_simulation(simulation_id) do
    case get_simulation(simulation_id) do
      nil -> {:error, :not_found}
      simulation -> Repo.delete(simulation)
    end
  end
end
