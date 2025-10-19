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

    # Define available device model types (from your existing models)
    device_models = [
      %{id: "hvac_fan_001", name: "HVAC Fan Controller", description: "Temperature control, fan speed control, humidity sensing"},
      %{id: "air_sensor_001", name: "Air Quality Sensor", description: "CO2 measurement, PM2.5 measurement, temperature measurement"}
    ]

    {:ok,
     assign(socket,
       current_user: current_user,
       simulations: simulations,
       device_models: device_models,
       model_quantities: %{},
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
  def handle_event("create_simulation", params, socket) do
    name = params["name"]

    # Extract model quantities from form params
    model_quantities =
      socket.assigns.device_models
      |> Enum.map(fn model ->
        quantity_str = params["model_#{model.id}"] || "0"
        case Integer.parse(quantity_str) do
          {quantity, ""} when quantity >= 0 -> {model.id, quantity}
          _ -> {model.id, 0}
        end
      end)
      |> Enum.into(%{})
      |> Enum.filter(fn {_key, value} -> value > 0 end)
      |> Enum.into(%{})

    # Validate that at least one device type has quantity > 0
    total_devices = Enum.sum(Map.values(model_quantities))

    if total_devices > 0 do
      case Simulations.create_simulation(%{
             name: name,
             model_quantities: model_quantities
           }) do
        {:ok, _simulation} ->
          simulations = Simulations.list_simulations()

          {:noreply,
           assign(socket,
             simulations: simulations,
             model_quantities: %{},
             message: "Simulation created successfully with #{total_devices} devices!"
           )}

        {:error, _changeset} ->
          {:noreply, assign(socket, message: "Failed to create simulation")}
      end
    else
      {:noreply, assign(socket, message: "Please specify at least one device type with quantity > 0")}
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
  def handle_info({:simulation_updated, updated_simulation}, socket) do
    # Update the simulations list with the updated simulation
    updated_simulations =
      socket.assigns.simulations
      |> Enum.map(fn sim ->
        if sim.id == updated_simulation.id, do: updated_simulation, else: sim
      end)

    {:noreply, assign(socket, simulations: updated_simulations)}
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
    <div style="padding: 16px; font-family: system-ui, Arial, sans-serif; background: #1a202c; min-height: 100vh; color: white;">
      <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 20px;">
        <h1 style="color: white;">Simulation Management</h1>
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

      <div style="margin: 20px 0; padding: 25px; border: 2px solid #4a5568; border-radius: 12px; background: #2d3748; box-shadow: 0 4px 6px rgba(0,0,0,0.3);">
        <h3 style="margin: 0 0 20px 0; color: #f7fafc; font-size: 1.3em; font-weight: 600;">Create New Simulation</h3>
        <form phx-submit="create_simulation">
          <div style="margin: 15px 0;">
            <label style="display: block; margin-bottom: 8px; color: #e2e8f0; font-weight: 500; font-size: 1em;">Simulation Name:</label>
            <input
              name="name"
              type="text"
              required
              placeholder="Enter simulation name..."
              style="width: 100%; max-width: 300px; padding: 10px 12px; border: 2px solid #4a5568; border-radius: 6px; font-size: 1em; background: #4a5568; color: #f7fafc; transition: border-color 0.2s;"
              onfocus="this.style.borderColor='#63b3ed'; this.style.outline='none';"
              onblur="this.style.borderColor='#4a5568';"
            />
          </div>

          <div style="margin: 15px 0;">
            <h4 style="margin-bottom: 15px; color: #e2e8f0; font-size: 1.1em;">Device Configuration:</h4>
            <%= for model <- @device_models do %>
              <div style="margin: 12px 0; padding: 15px; border: 2px solid #4a5568; border-radius: 8px; background: #4a5568; box-shadow: 0 2px 4px rgba(0,0,0,0.3);">
                <div style="display: flex; justify-content: space-between; align-items: flex-start;">
                  <div style="flex: 1; margin-right: 20px;">
                    <h5 style="margin: 0 0 8px 0; color: #f7fafc; font-size: 1.05em; font-weight: 600;">
                      <%= model.name %>
                    </h5>
                    <div style="font-size: 0.95em; color: #cbd5e0; line-height: 1.4;">
                      <%= model.description %>
                    </div>
                  </div>
                  <div style="display: flex; align-items: center; min-width: 120px;">
                    <label style="margin-right: 10px; color: #e2e8f0; font-weight: 500; font-size: 0.95em;">Quantity:</label>
                    <input
                      name={"model_#{model.id}"}
                      type="number"
                      min="0"
                      value={Map.get(@model_quantities, model.id, 0)}
                      style="padding: 6px 8px; width: 70px; border: 2px solid #718096; border-radius: 4px; font-size: 0.95em; text-align: center; background: #718096; color: #f7fafc; transition: border-color 0.2s;"
                      onfocus="this.style.borderColor='#63b3ed'; this.style.outline='none';"
                      onblur="this.style.borderColor='#718096';"
                    />
                  </div>
                </div>
              </div>
            <% end %>
          </div>

          <button
            type="submit"
            style="padding: 12px 24px; background: #4299e1; color: white; border: none; border-radius: 6px; cursor: pointer; font-size: 1em; font-weight: 500; transition: background-color 0.2s; margin-top: 10px;"
            onmouseover="this.style.backgroundColor='#3182ce';"
            onmouseout="this.style.backgroundColor='#4299e1';"
          >
            Create Simulation
          </button>
        </form>
      </div>

      <div style="margin: 20px 0; background: #2d3748; padding: 20px; border-radius: 8px;">
        <h3 style="color: white; margin: 0 0 15px 0;">Simulations</h3>
        <%= if Enum.empty?(@simulations) do %>
          <p style="color: #a0aec0;">No simulations created yet.</p>
        <% else %>
          <div style="display: grid; gap: 10px;">
            <%= for simulation <- @simulations do %>
              <% running = simulation_running?(simulation) %>
              <% is_starting = @starting_simulation_id == simulation.id %>
              <% is_stopping = @stopping_simulation_id == simulation.id %>

              <div style={"padding: 15px; border: 1px solid #4a5568; border-radius: 8px; background: #{cond do is_starting -> "#744210" ; is_stopping -> "#742a2a" ; running -> "#22543d" ; true -> "#4a5568" end};"}>
                <div style="display: flex; justify-content: space-between; align-items: center;">
                  <div>
                    <h4 style="margin: 0; color: white"><%= simulation.name %></h4>
                    <p style="margin: 5px 0; color: #a0aec0;">
                      Simulation ID: <%= simulation.id %> |
                      Total Devices: <%= Simulation.device_count(simulation) %> |
                      Status:
                      <span style={"color: #{cond do is_starting -> "#f6ad55" ; is_stopping -> "#fc8181" ; running -> "#68d391" ; true -> "#fc8181" end}; font-weight: bold;"}>
                        <%= cond do
                          is_starting -> "starting..."
                          is_stopping -> "stopping..."
                          running -> "running"
                          true -> "stopped"
                        end %>
                      </span> |
                      Created: <%= Calendar.strftime(simulation.updated_at, "%Y-%m-%d %H:%M") %>
                    </p>
                    <%!-- Show device model breakdown --%>
                    <%= if simulation.model_quantities && map_size(simulation.model_quantities) > 0 do %>
                      <div style="margin-top: 5px; font-size: 0.9em; color: #cbd5e0;">
                        Device Types:
                        <%= simulation.model_quantities
                        |> Enum.map(fn {model_key, count} ->
                          model_name = case model_key do
                            "hvac_fan_001" -> "HVAC Fans"
                            "air_sensor_001" -> "Air Sensors"
                            _ -> model_key
                          end
                          "#{model_name}(#{count})"
                        end)
                        |> Enum.join(", ") %>
                      </div>
                    <% end %>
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
