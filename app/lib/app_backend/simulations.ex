defmodule AppBackend.Simulations do
  @moduledoc """
  The Simulations context for managing simulation state.
  """

  import Ecto.Query, warn: false
  alias AppBackend.Repo
  alias AppBackend.Simulations.Simulation

  @doc """
  Gets all simulations for a user.
  """
  def list_user_simulations(user_id) do
    Repo.all(from s in Simulation,
             where: s.created_by == ^user_id,
             order_by: [desc: s.updated_at])
  end

  @doc """
  Gets a specific simulation by ID for a user.
  """
  def get_simulation(user_id, simulation_id) do
    Repo.get_by(Simulation, id: simulation_id, created_by: user_id)
  end

  @doc """
  Creates a new simulation.
  """
  def create_simulation(user_id, attrs) do
    %Simulation{}
    |> Simulation.changeset(Map.put(attrs, :created_by, user_id))
    |> Repo.insert()
  end

  @doc """
  Updates a simulation.
  """
  def update_simulation(user_id, simulation_id, attrs) do
    case get_simulation(user_id, simulation_id) do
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
  def delete_simulation(user_id, simulation_id) do
    case get_simulation(user_id, simulation_id) do
      nil -> {:error, :not_found}
      simulation -> Repo.delete(simulation)
    end
  end
end
