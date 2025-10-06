defmodule AppWeb.SimulationManagementLive do
  use AppWeb, :live_view

  alias AppBackend.Simulations
  alias AppBackend.Simulations.Simulation
  alias AppBackend.DockerManager

  @impl true
  def mount(_params, session, socket) do
    current_user = get_current_user(session)
    simulations = Simulations.list_simulations()

    if connected?(socket), do: Phoenix.PubSub.subscribe(AppBackend.PubSub, "simulations")

    {:ok,
     assign(socket,
       current_user: current_user,
       simulations: simulations,
       new_simulation: %{name: "", device_count: 0},
       message: nil,
       starting_simulation_id: nil,
       stopping_simulation_id: nil
     )}
  end

  defp get_current_user(session) do
    case session["user_id"] do
      nil -> nil
      user_id -> AppBackend.Accounts.get_user!(user_id)
    end
  end

  @impl true
  def handle_event("create_simulation", %{"name" => name, "device_count" => count_str}, socket) do
    case Integer.parse(count_str) do
      {count, ""} when count > 0 ->
        case Simulations.create_simulation(%{
               name: name,
               model_quantities: %{"default" => count}
             }) do
          {:ok, _simulation} ->
            simulations = Simulations.list_simulations()

            {:noreply,
             assign(socket,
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

  @impl true
  def handle_event("delete_simulation", %{"id" => simulation_id}, socket) do
    case Simulations.get_simulation(simulation_id) do
      nil ->
        {:noreply, assign(socket, message: "Simulation not found")}

      simulation ->
        # The stop is done here to ensure the container is gone before delete
        DockerManager.stop_simulation_container(simulation.id)

        case Simulations.delete_simulation(simulation_id) do
          {:ok, _simulation} ->
            simulations = Simulations.list_simulations()

            {:noreply,
             assign(socket,
               simulations: simulations,
               message: "Simulation deleted!"
             )}

          {:error, _} ->
            {:noreply, assign(socket, message: "Failed to delete simulation")}
        end
    end
  end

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

  defp simulation_running?(simulation) do
    DockerManager.simulation_running?(simulation.id)
  end

  @impl true
  def handle_info({:start_simulation, simulation}, socket) do
    case DockerManager.start_simulation_container(simulation.id) do
      {:ok, _container_name} ->
        device_count = Simulation.device_count(simulation)

        Tortoise.Connection.subscribe("app_backend_subscriber", [
          {AppBackend.MQTT.TopicManager.simulation_data_topic(simulation.id), 0},
          {AppBackend.MQTT.TopicManager.simulation_config_status_topic(simulation.id), 1}
        ])

        case AppBackend.MQTT.Publisher.set_device_count(simulation.id, device_count) do
          {:ok, _ref} ->
            {:noreply,
            assign(socket,
              message: "Simulation started and device count sent"
            )}

          {:error, reason} ->
            {:noreply,
            assign(socket,
              message: "Started container but failed to set device count: #{inspect(reason)}"
            )}
        end

      {:error, output} ->
        {:noreply,
        assign(socket,
          message: "Failed to start simulation container: #{output}",
          starting_simulation_id: nil
        )}
    end
  end

  @impl true
  def handle_info({:stop_simulation, simulation}, socket) do
    case DockerManager.stop_simulation_container(simulation.id) do
      :ok ->
        {:noreply,
        assign(socket,
          message: "Stopping simulation..."
        )}

      {:error, output} ->
        {:noreply,
        assign(socket,
          message: "Failed to stop container: #{output}",
          stopping_simulation_id: nil
        )}
    end
  end

  @impl true
  def handle_info({:simulation_status_changed, simulation_id, _status}, socket) do
    updated_simulations =
      Enum.map(socket.assigns.simulations, fn sim ->
        if sim.id == simulation_id do
          AppBackend.Simulations.get_simulation(sim.id)
        else
          sim
        end
      end)

    is_starting = socket.assigns.starting_simulation_id == simulation_id
    is_stopping = socket.assigns.stopping_simulation_id == simulation_id

    {:noreply,
    assign(socket,
      simulations: updated_simulations,
      message: nil,
      starting_simulation_id: if(is_starting, do: nil, else: socket.assigns.starting_simulation_id),
      stopping_simulation_id: if(is_stopping, do: nil, else: socket.assigns.stopping_simulation_id)
    )}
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

      <div style="margin: 20px 0;">
        <h3>Simulations</h3>
        <%= if Enum.empty?(@simulations) do %>
          <p>No simulations created yet.</p>
        <% else %>
          <div style="display: grid; gap: 10px;">
            <%= for simulation <- @simulations do %>
              <% running = simulation_running?(simulation) %>
              <% is_starting = @starting_simulation_id == simulation.id %>
              <% is_stopping = @stopping_simulation_id == simulation.id %>

              <div style={"padding: 15px; border: 1px solid #ddd; border-radius: 8px; background: #{cond do is_starting -> "#fffbe6" ; is_stopping -> "#fff2f1" ; running -> "#e8f5e8" ; true -> "#f9f9f9" end};"}>
                <div style="display: flex; justify-content: space-between; align-items: center;">
                  <div>
                    <h4 style="margin: 0; color: black"><%= simulation.name %></h4>
                    <p style="margin: 5px 0; color: #666;">
                      Simulation ID: <%= simulation.id %> |
                      Devices: <%= Simulation.device_count(simulation) %> |
                      Status:
                      <span style={"color: #{cond do is_starting -> "orange" ; is_stopping -> "red" ; running -> "green" ; true -> "gray" end};"}>
                        <%= cond do
                          is_starting -> "starting..."
                          is_stopping -> "stopping..."
                          running -> "running"
                          true -> "stopped"
                        end %>
                      </span> |
                      Created: <%= Calendar.strftime(simulation.updated_at, "%Y-%m-%d %H:%M") %>
                    </p>
                  </div>
                  <div>
                    <%= if running do %>
                      <a href={"/simulations/#{simulation.id}/devices"} style="padding: 5px 10px; background: #17a2b8; color: white; text-decoration: none; border-radius: 4px; margin-right: 5px;">
                        View Live
                      </a>
                      <button phx-click="stop_simulation" phx-value-id={simulation.id}
                              disabled={is_stopping || is_starting}
                              style="padding: 5px 10px; background: #dc3545; color: white; border: none; border-radius: 4px; cursor: pointer; margin-right: 5px;">
                        <%= if is_stopping, do: "Stopping...", else: "Stop" %>
                      </button>
                    <% else %>
                      <button phx-click="start_simulation" phx-value-id={simulation.id}
                              disabled={is_stopping || is_starting}
                              style="padding: 5px 10px; background: #28a745; color: white; border: none; border-radius: 4px; cursor: pointer; margin-right: 5px;">
                        <%= if is_starting, do: "Starting...", else: "Start" %>
                      </button>
                    <% end %>
                    <button phx-click="delete_simulation" phx-value-id={simulation.id}
                            disabled={is_stopping || is_starting}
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
