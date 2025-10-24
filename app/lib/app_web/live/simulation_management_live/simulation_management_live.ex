defmodule AppWeb.SimulationManagementLive do
  @moduledoc """
  Main LiveView for simulation management interface.
  Delegates to specialized modules for CRUD operations, lifecycle management, and filtering.
  """

  use AppWeb, :live_view
  alias AppBackend.Simulations
  alias AppBackend.Simulations.SimulationManager
  alias AppWeb.SimulationManagementLive.{State, SimulationOperations, SimulationLifecycle, Filters}
  require Logger

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: Phoenix.PubSub.subscribe(AppBackend.PubSub, "simulations")

    {:ok, State.initialize_socket(socket)}
  end

  # Modal events
  @impl true
  def handle_event("open_add_modal", _params, socket) do
    {:noreply, assign(socket, show_add_modal: true)}
  end

  @impl true
  def handle_event("close_add_modal", _params, socket) do
    {:noreply, assign(socket, show_add_modal: false)}
  end

  # CRUD operations
  @impl true
  def handle_event("create_simulation", params, socket) do
    {:noreply, SimulationOperations.create_simulation(socket, params)}
  end

  @impl true
  def handle_event("delete_simulation", %{"id" => simulation_id}, socket) do
    {:noreply, SimulationOperations.delete_simulation(socket, simulation_id)}
  end

  # Lifecycle operations
  @impl true
  def handle_event("start_simulation", %{"id" => simulation_id}, socket) do
    case Simulations.get_simulation(simulation_id) do
      nil ->
        {:noreply, assign(socket, message: "Simulation not found")}
      simulation ->
        socket = assign(socket, starting_simulation_id: simulation.id)
        send(self(), {:start_simulation, simulation})
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("stop_simulation", %{"id" => simulation_id}, socket) do
    case Simulations.get_simulation(simulation_id) do
      nil ->
        {:noreply, assign(socket, message: "Simulation not found")}
      simulation ->
        socket = assign(socket, stopping_simulation_id: simulation.id)
        send(self(), {:stop_simulation, simulation})
        {:noreply, socket}
    end
  end

  # Filter events
  @impl true
  def handle_event("show_filters_modal", _params, socket) do
    {:noreply, assign(socket, show_filters_modal: true)}
  end

  @impl true
  def handle_event("close_filters_modal", _params, socket) do
    {:noreply, assign(socket, show_filters_modal: false)}
  end

  @impl true
  def handle_event("apply_simulation_filters", params, socket) do
    {:noreply, Filters.apply_filters(socket, params)}
  end

  @impl true
  def handle_event("search_change", %{"value" => search_term}, socket) do
    {:noreply, Filters.update_search(socket, search_term)}
  end

  @impl true
  def handle_event("sort_change", params, socket) do
    {:noreply, Filters.update_sort(socket, params)}
  end

  @impl true
  def handle_event("clear_simulation_filters", _params, socket) do
    {:noreply, Filters.clear_filters(socket)}
  end

  # UI events
  @impl true
  def handle_event("clear_message", _params, socket) do
    {:noreply, assign(socket, message: nil)}
  end

  @impl true
  def handle_event("logout", _params, socket) do
    {:noreply,
     socket
     |> put_flash(:info, "You have been logged out")
     |> redirect(to: "/login")}
  end

  # PubSub message handlers
  @impl true
  def handle_info({{Tortoise, _client_id}, _ref, _result}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info({:simulation_updated, updated_simulation}, socket) do
    updated_simulations =
      socket.assigns.simulations
      |> Enum.map(fn sim ->
        if sim.id == updated_simulation.id, do: updated_simulation, else: sim
      end)

    {:noreply, assign(socket, simulations: updated_simulations)}
  end

  @impl true
  def handle_info({:start_simulation, simulation}, socket) do
    {:noreply, SimulationLifecycle.start_simulation(socket, simulation)}
  end

  @impl true
  def handle_info({:stop_simulation, simulation}, socket) do
    {:noreply, SimulationLifecycle.stop_simulation(socket, simulation)}
  end

  @impl true
  def handle_info({:simulation_status_changed, simulation_id, _status}, socket) do
    {:noreply, SimulationLifecycle.handle_status_change(socket, simulation_id)}
  end

  # Helper function
  defp simulation_running?(simulation) do
    SimulationManager.simulation_running?(simulation.id)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen text-gray-100 p-6">
      <AppWeb.SimulationManagementLive.Header.render />

      <AppWeb.SimulationManagementLive.MessageBanner.render message={@message} />

      <AppWeb.SimulationManagementLive.SimulationList.render
        simulations={@simulations}
        starting_simulation_id={@starting_simulation_id}
        stopping_simulation_id={@stopping_simulation_id}
        simulation_running_fn={&simulation_running?/1}
      />

      <AppWeb.SimulationManagementLive.AddSimulationModal.render
        show_add_modal={@show_add_modal}
        device_models={@device_models}
      />
    </div>
    """
  end
end
