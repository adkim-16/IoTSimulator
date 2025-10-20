defmodule AppWeb.DeviceControlLive do
  @moduledoc """
  MQTT Handler receives data from MQTT topic iot/devices
  Handler processes the data and broadcasts it to Phoenix PubSub channel "device_updates"
  LiveView subscribes to the PubSub channel "device_updates"
  LiveView receives the data and updates the UI
  """

  use AppWeb, :live_view
  alias AppBackend.Simulations
  alias AppBackend.Simulations.Simulation
  require Logger

  @impl true
  def mount(%{"sim" => simulation_id}, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(AppBackend.PubSub, "device_updates:#{simulation_id}")
      Logger.info("[DeviceControlLive] Subscribing to device_updates:#{simulation_id}")
    end

    simulation_state = load_simulation_state(simulation_id)
    Logger.info("Mounting DeviceControlLive for simulation_id=#{simulation_id} with state=#{inspect(simulation_state)}")

    device_table_headers = [
      "DEVICE_ID",
      "LOCATION",
      "STATUS",
      "BATTERY",
      "FREQUENCY",
      "TYPE",
      "VALUE",
      "LAST UPDATED",
      "SELECT"
    ]

    # Get available device models from the simulation
    device_models = case AppBackend.Simulations.get_simulation(simulation_id) do
      nil -> []
      simulation ->
        simulation.model_quantities
        |> Map.keys()
        |> Enum.map(fn model_key ->
          case model_key do
            "hvac_fan_001" -> %{id: "hvac_fan_001", name: "HVAC Fan Controller", description: "Temperature control, fan speed control, humidity sensing"}
            "air_sensor_001" -> %{id: "air_sensor_001", name: "Air Quality Sensor", description: "CO2 measurement, PM2.5 measurement, temperature measurement"}
            _ -> %{id: model_key, name: model_key, description: "Device model"}
          end
        end)
    end
    # 👇 Load all device data from DB (or other persistent source)
    device_value_list =
      load_devices_for_simulation(simulation_id)
      |> Enum.map(fn device ->
        device
        |> Map.put_new("selected", false)
        |> Map.put_new("last_updated", DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M:%S"))
      end)
      |> Enum.sort_by(& &1["id"])

    device_value_map =
      device_value_list
      |> Enum.map(&{&1["id"], &1})
      |> Enum.into(%{})

    # Pagination state
    current_page = 1
    page_size = 30
    pagination_result = paginate_devices(device_value_list, current_page, page_size)

    {:ok,
      assign(socket,
        simulation_id: simulation_id,
        device_count: simulation_state.device_count,
        device_status: simulation_state.device_status,
        new_device_count: simulation_state.device_count,
        loading: false,
        message: nil,
        show_actions_dropdown: false,
        show_add_devices_modal: false,
        device_models: device_models,
        add_device_quantities: %{},
        # current_user: current_user,
        device_table_headers: device_table_headers,
        device_value_map: device_value_map,
        device_value_list: pagination_result.devices,
        all_devices: device_value_list,
        current_page: current_page,
        page_size: page_size,
        total_pages: pagination_result.total_pages,
        total_devices: pagination_result.total_devices
      )}
  end

  # Pagination helper function
  defp paginate_devices(device_list, page, page_size) do
    total_devices = length(device_list)
    total_pages = max(1, div(total_devices, page_size) + if(rem(total_devices, page_size) > 0, do: 1, else: 0))
    offset = (page - 1) * page_size

    paginated_list = device_list |> Enum.slice(offset, page_size)

    %{
      devices: paginated_list,
      current_page: page,
      total_pages: total_pages,
      total_devices: total_devices
    }
  end

  # Helper function to load simulation state from database
  defp load_simulation_state(simulation_id) do
    case AppBackend.Simulations.get_simulation(simulation_id) do
      nil ->
        %{device_count: 0, device_status: []}

      simulation ->
        Logger.info("Loaded simulation state for #{simulation_id}")

        %{
          device_count: Simulation.device_count(simulation),
          device_status: []
        }
    end
  end

  # @impl true
  # def handle_event("logout", _params, socket) do
  #   {:noreply,
  #   socket
  #   |> put_flash(:info, "You have been logged out")
  #   |> redirect(to: "/login")}
  # end

  @impl true
  def handle_event("toggle_actions_dropdown", _params, socket) do
    {:noreply, assign(socket, show_actions_dropdown: !socket.assigns.show_actions_dropdown)}
  end

  @impl true
  def handle_event("show_add_devices_modal", _params, socket) do
    {:noreply, assign(socket, show_actions_dropdown: false, show_add_devices_modal: true)}
  end

  @impl true
  def handle_event("close_add_devices_modal", _params, socket) do
    {:noreply, assign(socket, show_add_devices_modal: false, add_device_quantities: %{})}
  end


  @impl true
  def handle_event("add_devices", params, socket) do
    require Logger
    Logger.info("Add devices event received with params: #{inspect(params)}")

    # Extract device quantities from form params
    add_quantities =
      socket.assigns.device_models
      |> Enum.map(fn model ->
        quantity_str = params["add_#{model.id}"] || "0"
        case Integer.parse(quantity_str) do
          {quantity, ""} when quantity > 0 -> {model.id, quantity}
          _ -> nil
        end
      end)
      |> Enum.filter(& &1)
      |> Enum.into(%{})

    Logger.info("Parsed add quantities: #{inspect(add_quantities)}")

    if map_size(add_quantities) > 0 do
      # Get current simulation and update model quantities
      case AppBackend.Simulations.get_simulation(socket.assigns.simulation_id) do
        nil ->
          Logger.error("Simulation not found for ID: #{socket.assigns.simulation_id}")
          {:noreply, assign(socket, message: "Simulation not found", show_add_devices_modal: false)}

        simulation ->
          Logger.info("Found simulation: #{inspect(simulation)}")
          # Calculate new model quantities
          new_model_quantities =
            Enum.reduce(add_quantities, simulation.model_quantities, fn {model_id, add_count}, acc ->
              current_count = Map.get(acc, model_id, 0)
              Map.put(acc, model_id, current_count + add_count)
            end)

          Logger.info("New model quantities: #{inspect(new_model_quantities)}")

          # Update simulation in database
          case AppBackend.Simulations.update_simulation(simulation.id, %{model_quantities: new_model_quantities}) do
            {:ok, updated_simulation} ->
              Logger.info("Successfully updated simulation: #{inspect(updated_simulation)}")
              # Send MQTT command to update device count
              new_total_count = AppBackend.Simulations.Simulation.device_count(updated_simulation)
              AppBackend.MQTT.Publisher.set_device_count(socket.assigns.simulation_id, new_total_count)

              # Broadcast update to simulation management page
              Phoenix.PubSub.broadcast(AppBackend.PubSub, "simulations", {:simulation_updated, updated_simulation})

              {:noreply,
                assign(socket,
                  show_add_devices_modal: false,
                  add_device_quantities: %{},
                  message: "Added devices successfully!"
                )
              }

            {:error, changeset} ->
              Logger.error("Failed to update simulation: #{inspect(changeset)}")
              {:noreply, assign(socket, message: "Failed to add devices: #{inspect(changeset.errors)}", show_add_devices_modal: false)}
          end
      end
    else
      Logger.info("No devices to add")
      {:noreply, assign(socket, message: "Please specify at least one device to add", show_add_devices_modal: false)}
    end
  end

  @impl true
  def handle_event("remove_selected_devices", _params, socket) do
    # Get selected devices
    selected_devices =
      socket.assigns.device_value_list
      |> Enum.filter(fn device -> Map.get(device, "selected", false) end)

    if length(selected_devices) > 0 do
      # Get current simulation
      case AppBackend.Simulations.get_simulation(socket.assigns.simulation_id) do
        nil ->
          {:noreply, assign(socket, message: "Simulation not found")}

        simulation ->
          # For now, we'll remove devices by reducing the total count
          # In a more advanced implementation, you'd track specific device IDs
          new_total_count = max(0, socket.assigns.device_count - length(selected_devices))

          # Send MQTT command to update device count
          AppBackend.MQTT.Publisher.set_device_count(socket.assigns.simulation_id, new_total_count)

          {:noreply,
            assign(socket,
              show_actions_dropdown: false,
              message: "Removed #{length(selected_devices)} device(s)"
            )
          }
      end
    else
      {:noreply,
        assign(socket,
          show_actions_dropdown: false,
          message: "No devices selected"
        )
      }
    end
  end

  @impl true
  def handle_event("toggle_row", %{"id" => device_id}, socket) do
    require Logger
    Logger.info("Toggle row event for device_id: #{device_id}")
    Logger.info("Current device_value_map keys: #{inspect(Map.keys(socket.assigns.device_value_map))}")

    # Toggle selection state for the device
    updated_device_value_map =
      case Map.get(socket.assigns.device_value_map, device_id) do
        nil ->
          Logger.warning("Device #{device_id} not found in device_value_map")
          # Device not found, return unchanged
          socket.assigns.device_value_map
        device ->
          Logger.info("Found device: #{inspect(device)}")
          updated_device = Map.put(device, "selected", !Map.get(device, "selected", false))
          Map.put(socket.assigns.device_value_map, device_id, updated_device)
      end

    updated_device_value_list = Map.values(updated_device_value_map) |> Enum.sort_by(& &1["id"])
    Logger.info("Updated device list length: #{length(updated_device_value_list)}")

    {:noreply,
      assign(socket,
        device_value_map: updated_device_value_map,
        device_value_list: updated_device_value_list
      )
    }
  end

  @impl true
  def handle_event("clear_message", _params, socket) do
    {:noreply, assign(socket, message: nil)}
  end

  @impl true
  def handle_event("close_dropdown", _params, socket) do
    {:noreply, assign(socket, show_actions_dropdown: false)}
  end

  @impl true
  def handle_event("stop_propagation", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("next_page", _params, socket) do
    if socket.assigns.current_page < socket.assigns.total_pages do
      new_page = socket.assigns.current_page + 1
      pagination_result = paginate_devices(socket.assigns.all_devices, new_page, socket.assigns.page_size)

      {:noreply, assign(socket,
        current_page: new_page,
        device_value_list: pagination_result.devices,
        total_pages: pagination_result.total_pages
      )}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("prev_page", _params, socket) do
    if socket.assigns.current_page > 1 do
      new_page = socket.assigns.current_page - 1
      pagination_result = paginate_devices(socket.assigns.all_devices, new_page, socket.assigns.page_size)

      {:noreply, assign(socket,
        current_page: new_page,
        device_value_list: pagination_result.devices,
        total_pages: pagination_result.total_pages
      )}
    else
      {:noreply, socket}
    end
  end

  @impl true
    def handle_info({:device_value_append, entry}, socket) do
      # add current timestamp to entry when value is updated
      entry =
        entry
        |> Map.put("selected", Map.get(entry, "selected", false))
        |> Map.put("last_updated", DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M:%S"))

      device_value_map = Map.put(socket.assigns.device_value_map, entry["id"], entry)
      all_devices =
        device_value_map
        |> Map.values()
        |> Enum.sort_by(& &1["id"])

      # Re-paginate with current page
      pagination_result = paginate_devices(all_devices, socket.assigns.current_page, socket.assigns.page_size)

      {:noreply,
        assign(socket,
          device_value_map: device_value_map,
          all_devices: all_devices,
          device_value_list: pagination_result.devices,
          total_pages: pagination_result.total_pages,
          total_devices: pagination_result.total_devices
        )}
    end

  # Handle device count updates (now simulation_id included in broadcast)
  @impl true
  def handle_info({:device_count_updated, sim_id, count}, socket) do
    if to_string(sim_id) == to_string(socket.assigns.simulation_id) do
      {:noreply,
      assign(socket,
        device_count: count,
        new_device_count: count,
        loading: false,
        message: "Device count updated to #{count}"
      )}
    else
      Logger.debug("[DeviceControlLive] Ignoring count update from sim_id=#{sim_id}, expected=#{socket.assigns.simulation_id}")
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:device_status_append, %{"simulation_id" => sim_id} = entry}, socket) do
    if to_string(sim_id) == to_string(socket.assigns.simulation_id) do
      updated_status = update_device_in_place(socket.assigns.device_status, entry)

      {:noreply, assign(socket, device_status: updated_status)}
    else
      # Ignore messages for other simulations
      Logger.debug("[DeviceControlLive] Ignoring device status from sim_id=#{sim_id}, expected=#{socket.assigns.simulation_id}")
      {:noreply, socket}
    end
  end

  # Ignore async Tortoise ack messages
  @impl true
  def handle_info({{Tortoise, _client_id}, _ref, _result}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info({:device_count_error, error_msg}, socket) do
    {:noreply, assign(socket, loading: false, message: error_msg)}
  end

  # Helper to update device in place by id
  defp update_device_in_place(device_status, %{"id" => device_id} = new_entry) do
    existing_index =
      Enum.find_index(device_status, fn entry ->
        id =
          cond do
            is_map(entry) and Map.has_key?(entry, "id") -> entry["id"]
            is_map(entry) and Map.has_key?(entry, :id) -> entry[:id]
            true -> nil
          end

        id == device_id
      end)

    case existing_index do
      nil -> device_status ++ [new_entry]
      index -> List.replace_at(device_status, index, new_entry)
    end
  end

  defp update_device_in_place(device_status, entry) do
    device_status ++ [entry]
  end

  # Helper function to get current user from session
  defp get_current_user(session) do
    case session["user_id"] do
      nil -> nil
      user_id -> AppBackend.Accounts.get_user!(user_id)
    end
  end

  # Helper function to load simulation state from database
  defp load_simulation_state(simulation_id) do
    case AppBackend.Simulations.get_simulation(simulation_id) do
      nil ->
        %{device_count: 0, device_status: []}

      simulation ->
        Logger.info("Loaded simulation state for #{simulation_id}")

        %{
          device_count: Simulation.device_count(simulation),
          device_status: []
        }
    end
  end

  defp load_devices_for_simulation(simulation_id) do
    simulation = AppBackend.Simulations.get_simulation(simulation_id)

    device_count =
      case simulation do
        nil -> 0
        sim -> AppBackend.Simulations.Simulation.device_count(sim)
      end

    1..device_count
    |> Enum.map(fn n ->
      %{
        "id" => n,
        "location" => nil,
        "status" => "TBD",
        "battery" => nil,
        "frequency" => nil,
        "type" => nil,
        "value" => nil,
        "last_updated" => nil,
        "selected" => false
      }
    end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div phx-click="close_dropdown">
      <h1 style="margin-bottom: 40px">🛠 CONTROL PANEL</h1>

      <%= if @message do %>
        <div style="margin: 8px 0; padding: 8px; border: 1px solid #999; background: #eef; display: flex; justify-content: space-between; align-items: center;">
          <div style="color: #000000ff"><%= @message %></div>
          <button phx-click="clear_message">clear</button>
        </div>
      <% end %>
      <div style="margin: 12px 0;">
        <label>Number of Devices: {@device_count}</label>
      </div>

      <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 16px;">
        <h2 style="margin: 0;">Devices:</h2>

        <div class="dropdown" style="position: relative; display: inline-block;" phx-click="stop_propagation">
          <button
            phx-click="toggle_actions_dropdown"
            class="btn btn-primary"
            style="padding: 8px 16px; background: #007bff; color: white; border: none; border-radius: 4px; cursor: pointer;"
          >
            Actions ▼
          </button>

          <%= if @show_actions_dropdown do %>
            <div class="dropdown-content" style="position: absolute; right: 0; background-color: #f9f9f9; min-width: 180px; box-shadow: 0px 8px 16px 0px rgba(0,0,0,0.2); z-index: 1; border-radius: 4px;">
              <button
                phx-click="show_add_devices_modal"
                style="width: 100%; padding: 12px 16px; text-align: left; border: none; background: none; cursor: pointer; border-bottom: 1px solid #ddd;"
                onmouseover="this.style.backgroundColor='#e9ecef'"
                onmouseout="this.style.backgroundColor='transparent'"
              >
                ➕ Add Devices
              </button>
              <button
                phx-click="remove_selected_devices"
                style="width: 100%; padding: 12px 16px; text-align: left; border: none; background: none; cursor: pointer;"
                onmouseover="this.style.backgroundColor='#e9ecef'"
                onmouseout="this.style.backgroundColor='transparent'"
              >
                🗑️ Remove Selected
              </button>
            </div>
          <% end %>
        </div>
      </div>

      <!-- Pagination Controls -->
      <div class="flex justify-between items-center mb-6 px-6 py-4 bg-white border border-gray-200 rounded-xl shadow-sm">
        <button
          phx-click="prev_page"
          disabled={@current_page == 1}
          class="flex items-center gap-2 px-4 py-2 text-sm font-medium text-gray-700 bg-gray-50 border border-gray-300 rounded-lg hover:bg-gray-100 hover:border-gray-400 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 disabled:bg-gray-100 disabled:text-gray-400 disabled:border-gray-200 disabled:cursor-not-allowed transition-all duration-200"
        >
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7"/>
          </svg>
          Previous
        </button>

        <div class="flex items-center gap-6">
          <span class="text-sm font-medium text-gray-600 mx-2">Page <%= @current_page % of <%= @total_pages %></span>
        </div>

        <button
          phx-click="next_page"
          disabled={@current_page == @total_pages}
          class="flex items-center gap-2 px-4 py-2 text-sm font-medium text-gray-700 bg-gray-50 border border-gray-300 rounded-lg hover:bg-gray-100 hover:border-gray-400 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 disabled:bg-gray-100 disabled:text-gray-400 disabled:border-gray-200 disabled:cursor-not-allowed transition-all duration-200"
        >
          Next
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7"/>
          </svg>
        </button>
      </div>

        <table class="device-table">
          <thead>
            <tr>
              <%= for header <- @device_table_headers do %>
                <th><%= header %></th>
              <% end %>
            </tr>
          </thead>

          <tbody id="device-table-body" phx-update="replace">
            <%= for entry <- @device_value_list do %>
              <tr id={"device-#{entry["id"]}"}>
                <td><%= entry["id"] %></td>
                <td>TBD</td>
                <%!-- TEMP: Hardcoded as online --%>
                <td>🌐 Online</td>
                <td>TBD</td>
                <td>TBD</td>
                <td>TBD</td>
                <td><%= entry["value"] %></td>
                <td><%= entry["last_updated"] %></td>
                <td style="text-align: center;">
                  <%!-- Checkbox still has bugs, will deal with later --%>
                  <input
                    type="checkbox"
                    phx-click="toggle_row"
                    phx-value-id={entry["id"]}
                    checked={entry["selected"]}
                  />
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
    </div>

    <%!-- Add Devices Modal --%>
    <%= if @show_add_devices_modal do %>
      <div style="position: fixed; top: 0; left: 0; width: 100%; height: 100%; background: rgba(0,0,0,0.5); z-index: 1000; display: flex; justify-content: center; align-items: center;" phx-click="close_add_devices_modal">
        <div style="background: white; padding: 25px; border-radius: 8px; max-width: 400px; width: 90%; box-shadow: 0 4px 6px rgba(0,0,0,0.1);" phx-click="stop_propagation">
          <h3 style="margin: 0 0 20px 0; color: #333;">Add Devices</h3>

          <form phx-submit="add_devices">
            <%= for model <- @device_models do %>
              <div style="margin: 12px 0; padding: 12px; border: 1px solid #ddd; border-radius: 6px;">
                <div style="display: flex; justify-content: space-between; align-items: center;">
                  <div>
                    <strong style="color: #333;"><%= model.name %></strong>
                    <div style="font-size: 0.9em; color: #666; margin-top: 2px;">
                      <%= model.description %>
                    </div>
                  </div>
                  <div style="display: flex; align-items: center;">
                    <label style="margin-right: 8px; font-size: 0.9em;">Add:</label>
                    <input
                      name={"add_#{model.id}"}
                      type="number"
                      min="0"
                      value="0"
                      style="padding: 4px; width: 60px; border: 1px solid #ccc; border-radius: 3px; text-align: center;"
                    />
                  </div>
                </div>
              </div>
            <% end %>

            <div style="display: flex; justify-content: flex-end; gap: 10px; margin-top: 20px;">
              <button
                type="button"
                phx-click="close_add_devices_modal"
                style="padding: 8px 16px; background: #6c757d; color: white; border: none; border-radius: 4px; cursor: pointer;"
              >
                Cancel
              </button>
              <button
                type="submit"
                style="padding: 8px 16px; background: #007bff; color: white; border: none; border-radius: 4px; cursor: pointer;"
              >
                Add Devices
              </button>
            </div>
          </form>
        </div>
      </div>
    <% end %>
    """
  end
end
