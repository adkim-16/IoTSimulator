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
  alias AppBackend.Devices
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
<<<<<<< HEAD
        # Store original unfiltered devices
        original_device_value_map: device_value_map,
        show_filters_modal: false,
        search_term: "",
        search_type: "contains",
        status_filter: "all",
=======
>>>>>>> c53a155b61b492ac3695ee403940984fd96921e8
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
  def handle_event("show_filters_modal", _params, socket) do
    {:noreply, assign(socket, show_filters_modal: true)}
  end

  @impl true
  def handle_event("close_filters_modal", _params, socket) do
    {:noreply, assign(socket, show_filters_modal: false)}
  end

  @impl true
  def handle_event("clear_filters", _params, socket) do
    # Get all devices from the original unfiltered map
    all_devices = Map.values(socket.assigns.original_device_value_map)

    # Apply pagination to all devices
    pagination_result = paginate_devices(all_devices, 1, socket.assigns.page_size)

    # Reset all filter values to default/empty state
    {:noreply, assign(socket,
      search_term: "",
      search_type: "contains",
      status_filter: "all",
      device_value_list: pagination_result.devices,
      device_value_map: socket.assigns.original_device_value_map,
      all_devices: all_devices,
      current_page: 1,
      total_pages: pagination_result.total_pages,
      total_devices: pagination_result.total_devices
    )}
  end

  @impl true
  def handle_event("apply_filters", params, socket) do
    search_term = params["search_term"] || ""
    search_type = params["search_type"] || "contains"
    status_filter = params["status_filter"] || "all"

    # Get all devices from the original unfiltered map
    all_devices = Map.values(socket.assigns.original_device_value_map)

    # Apply backend filtering to all devices
    filtered_devices = AppBackend.Devices.filter_devices(
      all_devices,
      %{search_term: search_term, search_type: search_type, status_filter: status_filter}
    )

    # Convert back to map format for consistency
    filtered_device_map =
      filtered_devices
      |> Enum.map(fn device -> {device["id"], device} end)
      |> Enum.into(%{})

    # Apply pagination to filtered results
    pagination_result = paginate_devices(filtered_devices, 1, socket.assigns.page_size)

    {:noreply, assign(socket,
      search_term: search_term,
      search_type: search_type,
      status_filter: status_filter,
      device_value_list: pagination_result.devices,
      device_value_map: filtered_device_map,
      all_devices: filtered_devices,
      current_page: 1,
      total_pages: pagination_result.total_pages,
      total_devices: pagination_result.total_devices,
      show_filters_modal: false
    )}
  end

  @impl true
  def handle_event("search_change", %{"value" => search_term}, socket) do
    # Get all devices from the original unfiltered map
    all_devices = Map.values(socket.assigns.original_device_value_map)

    # Apply real-time filtering as user types
    filtered_devices = AppBackend.Devices.filter_devices(
      all_devices,
      %{search_term: search_term, search_type: socket.assigns.search_type, status_filter: socket.assigns.status_filter}
    )

    filtered_device_map =
      filtered_devices
      |> Enum.map(fn device -> {device["id"], device} end)
      |> Enum.into(%{})

    # Apply pagination to filtered results
    pagination_result = paginate_devices(filtered_devices, 1, socket.assigns.page_size)

    {:noreply, assign(socket,
      search_term: search_term,
      device_value_list: pagination_result.devices,
      device_value_map: filtered_device_map,
      all_devices: filtered_devices,
      current_page: 1,
      total_pages: pagination_result.total_pages,
      total_devices: pagination_result.total_devices
    )}
  end

  @impl true
  def handle_event("status_filter_change", %{"value" => status_filter}, socket) do
    # Get all devices from the original unfiltered map
    all_devices = Map.values(socket.assigns.original_device_value_map)

    # Apply status filtering
    filtered_devices = AppBackend.Devices.filter_devices(
      all_devices,
      %{search_term: socket.assigns.search_term, status_filter: status_filter}
    )

    filtered_device_map =
      filtered_devices
      |> Enum.map(fn device -> {device["id"], device} end)
      |> Enum.into(%{})

    # Apply pagination to filtered results
    pagination_result = paginate_devices(filtered_devices, 1, socket.assigns.page_size)

    {:noreply, assign(socket,
      status_filter: status_filter,
      device_value_list: pagination_result.devices,
      device_value_map: filtered_device_map,
      all_devices: filtered_devices,
      current_page: 1,
      total_pages: pagination_result.total_pages,
      total_devices: pagination_result.total_devices
    )}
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
<<<<<<< HEAD

      {:noreply, assign(socket,
        current_page: new_page,
        device_value_list: pagination_result.devices,
        total_pages: pagination_result.total_pages,
        total_devices: pagination_result.total_devices
      )}
    else
      {:noreply, socket}
=======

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
>>>>>>> c53a155b61b492ac3695ee403940984fd96921e8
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
        total_pages: pagination_result.total_pages,
        total_devices: pagination_result.total_devices
      )}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:device_value_append, entry}, socket) do
    # Get existing device to preserve status and other fields
    existing_device = Map.get(socket.assigns.device_value_map, entry["id"], %{})

    # Check if this is a new device (no existing status)
    is_new_device = Map.get(existing_device, "status") == nil

    # Merge new entry with existing device, preserving status and other fields
    updated_entry =
      existing_device
      |> Map.merge(entry)
      |> Map.put("selected", Map.get(existing_device, "selected", false))
      |> Map.put("last_updated", DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M:%S"))
      |> Map.put("status", Map.get(existing_device, "status", "🔴 Offline"))  # Default status for new devices

    # Update both the current filtered map and the original unfiltered map
    updated_device_value_map = Map.put(socket.assigns.device_value_map, entry["id"], updated_entry)
    updated_original_device_value_map = Map.put(socket.assigns.original_device_value_map, entry["id"], updated_entry)

    # Apply current filters to the updated original map
    filtered_devices = AppBackend.Devices.filter_devices(
      Map.values(updated_original_device_value_map),
      %{search_term: socket.assigns.search_term, status_filter: socket.assigns.status_filter}
    )

    filtered_device_map =
      filtered_devices
      |> Enum.map(fn device -> {device["id"], device} end)
      |> Enum.into(%{})

    # Re-paginate with current page
    pagination_result = paginate_devices(filtered_devices, socket.assigns.current_page, socket.assigns.page_size)

    {:noreply,
      assign(socket,
        device_value_map: filtered_device_map,
        device_value_list: pagination_result.devices,
        original_device_value_map: updated_original_device_value_map,
        all_devices: filtered_devices,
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
      # Add some variety to device statuses for testing filters
      status = case rem(n, 2) do
        0 -> "🌐 Online"
        _ -> "🔴 Offline"
      end

      # Create more realistic device data for testing
      device_type = case rem(n, 2) do
        0 -> "hvac_fan_001"
        _ -> "air_sensor_001"
      end

      location = case rem(n, 4) do
        0 -> "Office Floor 1"
        1 -> "Office Floor 2"
        2 -> "Conference Room A"
        _ -> "Server Room"
      end

      %{
        "id" => n,
        "location" => location,
        "status" => status,
        "battery" => "#{rem(n, 100)}%",
        "frequency" => "#{50 + rem(n, 30)}Hz",
        "type" => device_type,
        "value" => "#{20 + rem(n, 60)}",
        "last_updated" => DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M:%S"),
        "selected" => false
      }
    end)
  end


  @impl true
  def render(assigns) do
    ~H"""
    <div phx-click="close_dropdown">
      <div class="flex justify-between items-center mb-8">
        <h1 class="text-3xl font-bold flex items-center gap-2">
          <svg width="50" height="50" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
            <path d="M2 6C2 4.89543 2.89543 4 4 4H20C21.1046 4 22 4.89543 22 6V18C22 19.1046 21.1046 20 20 20H4C2.89543 20 2 19.1046 2 18V6Z" fill="white"/>
            <path d="M8 8H16V16H8V8Z" fill="#1f2937"/>
            <circle cx="12" cy="12" r="2" fill="white"/>
            <path d="M6 2V4M18 2V4M6 20V22M18 20V22" stroke="white" stroke-width="2" stroke-linecap="round"/>
          </svg>
          LIVE VIEW
        </h1>
      </div>

      <%= if @message do %>
        <div style="margin: 8px 0; padding: 8px; border: 1px solid #999; background: #eef; display: flex; justify-content: space-between; align-items: center;">
          <div style="color: #000000ff"><%= @message %></div>
          <button phx-click="clear_message">clear</button>
        </div>
      <% end %>
      <!-- Device Count Display -->
      <div class="mb-4">
        <div class="text-white text-lg font-medium">
          Number of Devices: <span class="text-blue-400 font-bold">{@device_count}</span>
        </div>
      </div>

      <!-- Search and Actions Row -->
      <div class="flex justify-between items-center mb-4">
        <div class="flex items-center gap-4">
          <h2 class="text-white font-semibold">Devices:</h2>

          <!-- Search Input -->
          <div class="relative">
            <input
              type="text"
              placeholder="Search devices..."
              value={@search_term}
              phx-change="search_change"
              phx-debounce="150"
              class="pl-10 pr-4 py-2 bg-gray-700 text-white border border-gray-600 rounded-md w-80 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 transition-all"
            />
            <!-- Search Icon -->
            <div class="absolute left-3 top-1/2 transform -translate-y-1/2 text-gray-400">
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                <circle cx="11" cy="11" r="8"></circle>
                <path d="m21 21-4.35-4.35"></path>
              </svg>
            </div>
      </div>

          <!-- Filter Button -->
          <button
            phx-click="show_filters_modal"
            class="bg-gray-600 hover:bg-gray-500 text-white px-3 py-2 rounded-md transition-colors flex items-center gap-2"
          >
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <line x1="4" y1="21" x2="4" y2="14"></line>
              <line x1="4" y1="10" x2="4" y2="3"></line>
              <line x1="12" y1="21" x2="12" y2="12"></line>
              <line x1="12" y1="8" x2="12" y2="3"></line>
              <line x1="20" y1="21" x2="20" y2="16"></line>
              <line x1="20" y1="12" x2="20" y2="3"></line>
              <line x1="1" y1="14" x2="7" y2="14"></line>
              <line x1="9" y1="8" x2="15" y2="8"></line>
              <line x1="17" y1="16" x2="23" y2="16"></line>
            </svg>
            Filter
          </button>

          <!-- Device Count Display -->
          <div class="text-white text-sm">
            Showing <strong>{@device_count}</strong> of <strong>{@device_count}</strong> devices
          </div>
        </div>

        <!-- Actions Button -->
        <div class="relative" phx-click="stop_propagation">
          <button
            phx-click="toggle_actions_dropdown"
            class="bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-md transition-colors"
          >
            Actions ▼
          </button>

          <%= if @show_actions_dropdown do %>
            <div class="absolute right-0 mt-2 bg-gray-700 min-w-48 shadow-lg z-10 rounded-md border border-gray-600">
              <button
                phx-click="show_add_devices_modal"
                class="w-full px-4 py-3 text-left text-white hover:bg-gray-600 transition-colors border-b border-gray-600"
              >
                ➕ Add Devices
              </button>
              <button
                phx-click="remove_selected_devices"
                class="w-full px-4 py-3 text-left text-white hover:bg-gray-600 transition-colors"
              >
                🗑️ Remove Selected
              </button>
            </div>
          <% end %>
        </div>
      </div>

<<<<<<< HEAD
      <!-- Advanced Filtering Modal -->
      <%= if @show_filters_modal do %>
        <div class="fixed inset-0 bg-black/60 flex items-center justify-center z-50" phx-click="close_filters_modal">
        <div class="bg-gray-800 rounded-lg p-6 w-full max-w-md shadow-xl border border-gray-600" phx-click="stop_propagation">
          <div class="flex justify-between items-center mb-6">
            <h3 class="text-xl font-bold text-white">Advanced Filtering</h3>
            <button phx-click="close_filters_modal" class="text-gray-400 hover:text-white transition-colors">
              <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                <line x1="18" y1="6" x2="6" y2="18"></line>
                <line x1="6" y1="6" x2="18" y2="18"></line>
              </svg>
            </button>
          </div>
=======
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
>>>>>>> c53a155b61b492ac3695ee403940984fd96921e8

            <form phx-submit="apply_filters">
              <div class="space-y-4">
                <!-- Search Term with Options -->
                <div>
                  <label class="block text-white text-sm font-medium mb-2">Search Term</label>
                  <div class="flex gap-2">
                    <select
                      name="search_type"
                      class="bg-gray-700 text-white border border-gray-600 rounded-md px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500"
                    >
                      <option value="contains" selected={@search_type == "contains"}>Contains</option>
                      <option value="starts_with" selected={@search_type == "starts_with"}>Starts With</option>
                      <option value="ends_with" selected={@search_type == "ends_with"}>Ends With</option>
                    </select>
                    <input
                      type="text"
                      name="search_term"
                      placeholder="Enter search term..."
                      value={@search_term}
                      class="bg-gray-700 text-white border border-gray-600 rounded-md px-3 py-2 text-sm flex-1 focus:outline-none focus:ring-2 focus:ring-blue-500"
                    />
                  </div>
                </div>

                <!-- Status Filter -->
                <div>
                  <label class="block text-white text-sm font-medium mb-2">Status</label>
                  <select
                    name="status_filter"
                    class="bg-gray-700 text-white border border-gray-600 rounded-md px-3 py-2 text-sm w-full focus:outline-none focus:ring-2 focus:ring-blue-500"
                  >
                    <option value="all" selected={@status_filter == "all"}>All</option>
                    <option value="online" selected={@status_filter == "online"}>🌐 Online</option>
                    <option value="offline" selected={@status_filter == "offline"}>🔴 Offline</option>
                  </select>
                </div>
              </div>

              <div class="mt-6 flex gap-3">
                <button type="button" phx-click="clear_filters" class="flex-1 bg-gray-600 hover:bg-gray-500 text-white font-medium py-2 px-4 rounded-md transition-colors">
                  Clear Filters
                </button>
                <button type="submit" class="flex-1 bg-blue-600 hover:bg-blue-700 text-white font-medium py-2 px-4 rounded-md transition-colors">
                  Apply Filters
                </button>
              </div>
            </form>
          </div>
        </div>
      <% end %>


      <!-- Pagination Controls -->
      <div class="flex justify-between items-center mb-6">
        <button
          phx-click="prev_page"
          disabled={@current_page == 1}
          class="flex items-center gap-2 px-4 py-2 text-sm font-medium text-white bg-gray-700 border border-gray-600 rounded-lg hover:bg-gray-600 hover:border-gray-500 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 focus:ring-offset-gray-800 disabled:bg-gray-800 disabled:text-gray-500 disabled:border-gray-700 disabled:cursor-not-allowed transition-all duration-200"
        >
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7"/>
          </svg>
          Previous
        </button>

        <div class="flex items-center gap-6">
          <span class="text-sm font-medium text-gray-300">Page <%= @current_page %> of <%= @total_pages %></span>
        </div>

        <button
          phx-click="next_page"
          disabled={@current_page == @total_pages}
          class="flex items-center gap-2 px-4 py-2 text-sm font-medium text-white bg-gray-700 border border-gray-600 rounded-lg hover:bg-gray-600 hover:border-gray-500 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 focus:ring-offset-gray-800 disabled:bg-gray-800 disabled:text-gray-500 disabled:border-gray-700 disabled:cursor-not-allowed transition-all duration-200"
        >
          Next
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7"/>
          </svg>
        </button>
      </div>

        <div class="bg-gray-800 rounded-lg overflow-hidden">
          <table class="w-full border-collapse">
            <thead class="bg-gray-700">
              <tr>
                <%= for header <- @device_table_headers do %>
                    <th class="px-4 py-3 text-left text-xs font-medium text-gray-300 uppercase tracking-wider border-r border-gray-600 last:border-r-0"><%= header %></th>
                <% end %>
              </tr>
            </thead>

            <tbody id="device-table-body" phx-update="replace" class="bg-gray-800 divide-y divide-gray-700">
            <%= for entry <- @device_value_list do %>
                <tr id={"device-#{entry["id"]}"} class="hover:bg-gray-700 transition-colors">
                  <td class="px-4 py-3 text-sm text-white border-r border-gray-600"><%= entry["id"] %></td>
                  <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600">TBD</td>
                  <td class="px-4 py-3 text-sm text-white border-r border-gray-600"><%= entry["status"] %></td>
                  <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600">TBD</td>
                  <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600">TBD</td>
                  <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600">TBD</td>
                  <td class="px-4 py-3 text-sm text-white border-r border-gray-600"><%= entry["value"] %></td>
                  <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600"><%= entry["last_updated"] %></td>
                  <td class="px-4 py-3 text-center">
                  <input
                    type="checkbox"
                    phx-click="toggle_row"
                    phx-value-id={entry["id"]}
                    checked={entry["selected"]}
                      class="w-4 h-4 text-blue-600 bg-gray-700 border-gray-600 rounded focus:ring-blue-500 focus:ring-2"
                  />
                </td>
              </tr>
            <% end %>
          </tbody>
        </table>
        </div>
    </div>

    <%!-- Add Devices Modal --%>
    <%= if @show_add_devices_modal do %>
      <div class="fixed inset-0 bg-black/60 flex items-center justify-center z-50" phx-click="close_add_devices_modal">
        <div class="bg-gray-800 rounded-lg p-6 w-full max-w-md shadow-xl border border-gray-600" phx-click="stop_propagation">
          <h3 class="text-xl font-bold text-white text-center mb-6">Add Devices</h3>

          <form phx-submit="add_devices">
            <%= for model <- @device_models do %>
              <div class="mb-4 p-4 bg-gray-700 border border-gray-600 rounded-lg">
                <div class="flex justify-between items-center">
                  <div>
                    <strong class="text-white"><%= model.name %></strong>
                    <div class="text-sm text-gray-300 mt-1">
                      <%= model.description %>
                    </div>
                  </div>
                  <div class="flex items-center">
                    <label class="text-white text-sm mr-2">Add:</label>
                    <input
                      name={"add_#{model.id}"}
                      type="number"
                      min="0"
                      value="0"
                      class="bg-gray-600 text-white border border-gray-500 rounded px-2 py-1 w-16 text-center focus:outline-none focus:ring-2 focus:ring-blue-500"
                    />
                  </div>
                </div>
              </div>
            <% end %>

            <div class="flex justify-end gap-3 mt-6">
              <button
                type="button"
                phx-click="close_add_devices_modal"
                class="bg-gray-600 hover:bg-gray-500 text-white font-medium py-2 px-4 rounded-md transition-colors"
              >
                Cancel
              </button>
              <button
                type="submit"
                class="bg-blue-600 hover:bg-blue-700 text-white font-medium py-2 px-4 rounded-md transition-colors"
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
