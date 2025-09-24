defmodule AppBackend.Simulations do
  @moduledoc """
  The Simulations context for managing simulation state.
  """

  import Ecto.Query, warn: false
  alias AppBackend.Repo
  alias AppBackend.Simulations.Simulation

  @doc """
  Gets the active simulation for a user.
  """
  def get_active_simulation(user_id) do
    Repo.get_by(Simulation, created_by: user_id, is_active: true)
  end

  @doc """
  Creates or updates the active simulation for a user.
  """
  def set_active_simulation(user_id, device_count) do
    case get_active_simulation(user_id) do
      nil ->
        # Create new active simulation
        %Simulation{}
        |> Simulation.changeset(%{
          name: "Active Simulation",
          status: "running",
          device_count: device_count,
          is_active: true,
          created_by: user_id,
          model_quantities: %{"default" => device_count}
        })
        |> Repo.insert()

      simulation ->
        # Update existing simulation
        status = if device_count > 0, do: "running", else: "stopped"
        simulation
        |> Simulation.changeset(%{
          device_count: device_count,
          status: status
        })
        |> Repo.update()
    end
  end

  @doc """
  Stops the active simulation for a user.
  """
  def stop_active_simulation(user_id) do
    case get_active_simulation(user_id) do
      nil -> {:ok, nil}
      simulation ->
        simulation
        |> Simulation.changeset(%{
          status: "stopped",
          device_count: 0,
          is_active: false
        })
        |> Repo.update()
    end
  end

  @doc """
  Gets all simulations for a user.
  """
  def list_user_simulations(user_id) do
    Repo.all(from s in Simulation, where: s.created_by == ^user_id)
  end
end
