defmodule AppWeb.SimulationManagementLive do
  use AppWeb, :live_view
  alias AppBackend.Simulations
  alias AppBackend.Simulations.Simulation
  alias AppBackend.RunningSimulations
# gets curr users from the database and set up the the initial state for the liveview with
# current_user - The logged-in user
#simulations - List of user's saved simulations
#new_simulation - Empty form for creating new simulations
#message - For displaying status messages
  @impl true
  def mount(_params, session, socket) do
    current_user = get_current_user(session)
    simulations = Simulations.list_user_simulations(current_user.id)

    {:ok, assign(socket,
      current_user: current_user,
      simulations: simulations,
      new_simulation: %{name: "", device_count: 0},
      message: nil
    )}
  end
#after user has logged in and authenticated, this function is called to get the current user from the session
# this will show the previous simulations associated with user in ui
  defp get_current_user(session) do
    case session["user_id"] do
      nil -> nil
      user_id -> AppBackend.Accounts.get_user!(user_id)
    end
  end
# callback for various behaviors ( create, start, stop, delete ) sim
#imp tag lls the Elixir compiler that the function below it is implementing a callback from a behavior (like a protocol or interface).
  @impl true
  def handle_event("create_simulation", %{"name" => name, "device_count" => count_str}, socket) do
    case Integer.parse(count_str) do
      {count, ""} when count > 0 ->
        case Simulations.create_simulation(socket.assigns.current_user.id, %{
          name: name,
          model_quantities: %{"default" => count} # edit this later to include the hvac and air sensor models ( total quant would be sum of those)
        }) do
          {:ok, _simulation} ->
            #socket.assigns.current_user.id is the user id of the current user
            # i guess this is retreived from the session
            simulations = Simulations.list_user_simulations(socket.assigns.current_user.id)
            {:noreply, assign(socket,
              simulations: simulations,
              new_simulation: %{name: "", device_count: 0},
              message: "Simulation created successfully!"
            )}
          {:error, _changeset} ->
            {:noreply, assign(socket, message: "Failed to create simulation")}
        end
      _ ->
        {:noreply, assign(socket, message: "Invalid device count")}
    end
  end


  @impl true
  def handle_event("start_simulation", %{"id" => simulation_id}, socket) do
    case Simulations.get_simulation(socket.assigns.current_user.id, simulation_id) do
      nil ->
        {:noreply, assign(socket, message: "Simulation not found")}
      simulation ->
        # Set this simulation as running
        RunningSimulations.set_running_simulation(socket.assigns.current_user.id, simulation.id)

        # Send MQTT command to start the simulation
        case AppBackend.MQTTPublisher.set_device_count(Simulation.device_count(simulation)) do
          {:ok, :published} ->
            # Redirect to devices page immediately
            {:noreply, redirect(socket, to: "/devices")}
          {:error, reason} ->
            {:noreply, assign(socket, message: "Failed to start simulation: #{inspect(reason)}")}
        end
    end
  end

  @impl true
  def handle_event("stop_simulation", _params, socket) do
    # Stop the running simulation
    RunningSimulations.stop_running_simulation(socket.assigns.current_user.id)

    # Send MQTT command to stop the simulation
    case AppBackend.MQTTPublisher.set_device_count(0) do
      {:ok, :published} ->
        simulations = Simulations.list_user_simulations(socket.assigns.current_user.id)

        {:noreply, assign(socket,
          simulations: simulations,
          message: "Simulation stopped!"
        )}
      {:error, reason} ->
        {:noreply, assign(socket, message: "Failed to stop simulation: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("delete_simulation", %{"id" => simulation_id}, socket) do
    # If this simulation is running, stop it first
    if RunningSimulations.is_simulation_running?(socket.assigns.current_user.id, simulation_id) do
      RunningSimulations.stop_running_simulation(socket.assigns.current_user.id)
    end

    case Simulations.delete_simulation(socket.assigns.current_user.id, simulation_id) do
      {:ok, _simulation} ->
        simulations = Simulations.list_user_simulations(socket.assigns.current_user.id)
        {:noreply, assign(socket,
          simulations: simulations,
          message: "Simulation deleted!"
        )}
      {:error, :not_found} ->
        {:noreply, assign(socket, message: "Simulation not found")}
    end
  end



  @impl true
  def handle_event("clear_message", _params, socket) do
    {:noreply, assign(socket, message: nil)}
  end

  @impl true
  def handle_event("logout", _params, socket) do
    # Stop any running simulation on logout
    RunningSimulations.stop_running_simulation(socket.assigns.current_user.id)

    {:noreply,
     socket
     |> put_flash(:info, "You have been logged out")
     |> redirect(to: "/login")}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div style="padding: 16px; font-family: system-ui, Arial, sans-serif;">
      <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 20px;">
        <h1>Simulation Management</h1>
        <%!-- <div>
          <span style="margin-right: 15px;">Welcome, <%= @current_user.username %>!</span>

          <button phx-click="logout" style="color: #666; text-decoration: none; background: none; border: none; cursor: pointer;">Logout</button>
        </div> --%>
      </div>

      <%= if @message do %>
        <div style="margin: 8px 0; padding: 8px; border: 1px solid #999; background: #eef;">
          <span style="color: black;"><%= raw(@message) %></span>
          <button phx-click="clear_message" style="margin-left: 8px;">clear</button>
        </div>
      <% end %>

      <!-- Create New Simulation -->
      <div style="margin: 20px 0; padding: 20px; border: 1px solid #ddd; border-radius: 8px;">
        <h3>Create New Simulation</h3>
        <form phx-submit="create_simulation">
          <div style="margin: 10px 0;">
            <label>Simulation Name:</label>
            <input name="name" type="text" required style="margin-left: 10px; padding: 5px; width: 200px;" />
          </div>
          <div style="margin: 10px 0;">
            <label>Device Count:</label>
            <input name="device_count" type="number" min="1" required style="margin-left: 10px; padding: 5px; width: 100px;" />
          </div>
          <button type="submit" style="padding: 8px 16px; background: #007bff; color: white; border: none; border-radius: 4px; cursor: pointer;">
            Create Simulation
          </button>
        </form>
      </div>

      <!-- List Simulations -->
      <div style="margin: 20px 0;">
        <h3>Your Simulations</h3>
        <%= if Enum.empty?(@simulations) do %>
          <p>No simulations created yet.</p>
        <% else %>
          <div style="display: grid; gap: 10px;">
            <%= for simulation <- @simulations do %>
              <div style={"padding: 15px; border: 1px solid #ddd; border-radius: 8px; background: #{if AppBackend.RunningSimulations.is_simulation_running?(@current_user.id, simulation.id), do: "#e8f5e8", else: "#f9f9f9"};"}>
                <div style="display: flex; justify-content: space-between; align-items: center;">
                  <div>
                    <h4 style="margin: 0; color: black"><%= simulation.name %></h4>
                    <p style="margin: 5px 0; color: #666;">
                      Devices: <%= Simulation.device_count(simulation) %> |
                      Status: <span style={"color: #{if AppBackend.RunningSimulations.is_simulation_running?(@current_user.id, simulation.id), do: "green", else: "gray"};"}><%= if AppBackend.RunningSimulations.is_simulation_running?(@current_user.id, simulation.id), do: "running", else: "stopped" %></span> |
                      Created: <%= Calendar.strftime(simulation.updated_at, "%Y-%m-%d %H:%M") %>
                    </p>
                  </div>
                  <div>
                    <%= if AppBackend.RunningSimulations.is_simulation_running?(@current_user.id, simulation.id) do %>
                      <a href="/devices" style="padding: 5px 10px; background: #17a2b8; color: white; text-decoration: none; border-radius: 4px; margin-right: 5px;">View Live</a>
                      <button phx-click="stop_simulation"
                              style="padding: 5px 10px; background: #dc3545; color: white; border: none; border-radius: 4px; cursor: pointer; margin-right: 5px;">
                        Stop
                      </button>
                    <% else %>
                      <button phx-click="start_simulation" phx-value-id={simulation.id}
                              style="padding: 5px 10px; background: #28a745; color: white; border: none; border-radius: 4px; cursor: pointer; margin-right: 5px;">
                        Start
                      </button>
                    <% end %>
                    <button phx-click="delete_simulation" phx-value-id={simulation.id}
                            style="padding: 5px 10px; background: #6c757d; color: white; border: none; border-radius: 4px; cursor: pointer;">
                      Delete
                    </button>
                  </div>
                </div>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end
end




# right now when sim is stopped  and you view the devices page, you will see device count as 0, since that is the command that is sent to the mqtt broker to stop sim
#next steps is to be able to show the last vaalues that was displayed when sim was running
# when the devices are spawning, the ids should be in order, rightn now its random
# add some functoinaltiy where you can view simulation data in stopped or running state from simulations page
# the reloading with stop sim is buggy right now, have to manually refresh
# add  a button to view simulation data in stopped or running state from simulations page, right not its there for running
# I need to reference the endpoint devices/ simulation_id to be able to get the simulation facts from the database
#instead of /devices, we should be directed to /simulations/simulation_id so that we can see correct simulation data even in stopped state
