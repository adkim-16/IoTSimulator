defmodule AppBackend.Simulations do
  @moduledoc """
  The Simulations context for managing simulation state
  """

  import Ecto.Query, warn: false

  alias AppBackend.Repo
  alias AppBackend.Simulations.Simulation
  alias AppBackend.DockerManager
  alias AppBackend.Filtering

  @doc """
  Starts a simulation (if not already running)
  """
  def start_simulation(simulation_id) do
    if DockerManager.simulation_running?(simulation_id) do
      {:error, :already_running}
    else
      DockerManager.start_simulation_container(simulation_id)
    end
  end

  @doc """
  Stops a simulation (if it's running)
  """
  def stop_simulation(simulation_id) do
    if DockerManager.simulation_running?(simulation_id) do
      DockerManager.stop_simulation_container(simulation_id)
    else
      {:error, :not_running}
    end
  end

  @doc """
  Gets all simulations for a user
  """
  def list_simulations() do
    Repo.all(Simulation)
  end

  @doc """
  Gets simulations with filtering, sorting, and pagination options.

  ## Options

  - `:filters` - Map of filters to apply (search, status, date_from, date_to)
  - `:sort_by` - Field to sort by (name, created_at, updated_at)
  - `:sort_direction` - Sort direction ("asc" or "desc")
  - `:page` - Page number for pagination
  - `:page_size` - Number of items per page

  ## Examples

      iex> list_simulations_with_filters(%{filters: %{search: "office"}})
      # Returns simulations with "office" in the name

      iex> list_simulations_with_filters(%{sort_by: "created_at", sort_direction: "desc"})
      # Returns simulations sorted by creation date descending
  """
  def list_simulations_with_filters(options \\ %{}) do
    filters = Map.get(options, :filters, %{})
    sort_by = Map.get(options, :sort_by)
    sort_direction = Map.get(options, :sort_direction, "asc")
    page = Map.get(options, :page, 1)
    page_size = Map.get(options, :page_size, 50)

    Simulation
    |> Filtering.apply_filters(filters)
    |> Filtering.apply_sorting(sort_by, sort_direction)
    |> Filtering.apply_pagination(page, page_size)
    |> Repo.all()
  end

  @doc """
  Gets a specific simulation by ID for a user
  """
  def get_simulation(simulation_id) do
    Repo.get_by(Simulation, id: simulation_id)
  end

  @doc """
  Creates a new simulation
  """
  def create_simulation(attrs) do
    %Simulation{}
    |> Simulation.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a simulation
  """
  def update_simulation(simulation_id, attrs) do
    case get_simulation(simulation_id) do
      nil ->
        {:error, :not_found}

      simulation ->
        simulation
        |> Simulation.changeset(attrs)
        |> Repo.update()
    end
  end

  @doc """
  Deletes a simulation
  """
  def delete_simulation(simulation_id) do
    case get_simulation(simulation_id) do
      nil -> {:error, :not_found}
      simulation -> Repo.delete(simulation)
    end
  end
end
