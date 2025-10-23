defmodule AppWeb.DeviceControlLive do
  @moduledoc """
  MQTT Handler receives data from MQTT topic iot/devices
  Handler processes the data and broadcasts it to Phoenix PubSub channel "device_updates"
  SimulationState GenServer subscribes to "device_updates" and maintains state
  LiveView subscribes to "simulation_state" from GenServer and updates the UI
  """

  use AppWeb, :live_view
  alias AppBackend.Simulations
  alias AppBackend.Simulations.Simulation
  alias AppBackend.Simulations.SimulationState
  alias AppBackend.Devices.Devices
  require Logger

  @page_size 30

  @impl true
  def mount(%{"sim" => simulation_id}, _session, socket) do
    if connected?(socket) do
      # Subscribe to state updates from GenServer
      Phoenix.PubSub.subscribe(AppBackend.PubSub, "simulation_state:#{simulation_id}")
      Logger.info("[DeviceControlLive] Subscribing to simulation_state:#{simulation_id}")
    end

    # Get state from GenServer instead of loading from DB
    state = case SimulationState.get_state(simulation_id) do
      {:error, :not_found} ->
        Logger.warning("No SimulationState GenServer found for #{simulation_id}")
        %{device_count: 0, device_status: %{}, device_value_map: %{}, device_value_list: []}
      state when is_map(state) ->
        Logger.info("[DeviceControlLive] Loaded state with #{state.device_count} devices")
        state
    end

    device_table_headers = [
      "DEVICE_ID", "LOCATION", "STATUS", "BATTERY", "FREQUENCY", "TYPE", "VALUE", "LAST UPDATED", "SELECT"
    ]

    device_models = case Simulations.get_simulation(simulation_id) do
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

    # Calculate pagination
    total_devices = length(state.device_value_list)
    total_pages = max(1, ceil(total_devices / @page_size))
    paginated_list = Enum.take(state.device_value_list, @page_size)

    {:ok, assign(socket,
      simulation_id: simulation_id,
      device_count: state.device_count,
      device_status: state.device_status,
      new_device_count: state.device_count,
      loading: false,
      message: nil,
      show_actions_dropdown: false,
      show_add_devices_modal: false,
      device_models: device_models,
      add_device_quantities: %{},
      device_table_headers: device_table_headers,
      device_value_map: state.device_value_map,
      device_value_list: paginated_list,
      all_devices: state.device_value_list,
      original_device_value_map: state.device_value_map,
      current_page: 1,
      total_pages: total_pages,
      page_size: @page_size,
      total_devices: total_devices,
      show_filters_modal: false,
      search_term: "",
      search_type: "contains",
      status_filter: "all"
    )}
  end

  # Handle an individual device update
  @impl true
  def handle_info({:device_updated, device_id, updated_device}, socket) do
    updated_map = Map.put(socket.assigns.device_value_map, device_id, updated_device)

    # Only update the changed device in the list
    updated_list = Enum.map(socket.assigns.device_value_list, fn device ->
      if device["id"] == device_id, do: updated_device, else: device
    end)

    {:noreply, assign(socket,
      device_value_map: updated_map,
      device_value_list: updated_list
    )}
  end

  # Handle a full state update
  @impl true
  def handle_info({:state_updated, new_state}, socket) do
    # Apply current filters to new state
    filtered_devices = apply_filters(
      new_state.device_value_list,
      socket.assigns.search_term,
      socket.assigns.search_type,
      socket.assigns.status_filter
    )

    total_devices = length(filtered_devices)
    total_pages = max(1, ceil(total_devices / socket.assigns.page_size))

    # Recalculate current page if needed
    current_page = min(socket.assigns.current_page, total_pages)

    paginated_list = paginate_list(filtered_devices, current_page, socket.assigns.page_size)

    {:noreply, assign(socket,
      device_value_map: new_state.device_value_map,
      device_value_list: paginated_list,
      all_devices: filtered_devices,
      original_device_value_map: new_state.device_value_map,
      device_count: new_state.device_count,
      total_pages: total_pages,
      total_devices: total_devices,
      current_page: current_page
    )}
  end

  # Handle pagination next event
  @impl true
  def handle_event("next_page", _params, socket) do
    if socket.assigns.current_page < socket.assigns.total_pages do
      new_page = socket.assigns.current_page + 1
      paginated_list = paginate_list(socket.assigns.all_devices, new_page, socket.assigns.page_size)

      {:noreply, assign(socket, current_page: new_page, device_value_list: paginated_list)}
    else
      {:noreply, socket}
    end
  end

  # Handle pagination previous event
  @impl true
  def handle_event("prev_page", _params, socket) do
    if socket.assigns.current_page > 1 do
      new_page = socket.assigns.current_page - 1
      paginated_list = paginate_list(socket.assigns.all_devices, new_page, socket.assigns.page_size)

      {:noreply, assign(socket, current_page: new_page, device_value_list: paginated_list)}
    else
      {:noreply, socket}
    end
  end

  # Handle toggle actions dropdown
  @impl true
  def handle_event("toggle_actions_dropdown", _params, socket) do
    {:noreply, assign(socket, show_actions_dropdown: !socket.assigns.show_actions_dropdown)}
  end

  # Handle show add devices modal
  @impl true
  def handle_event("show_add_devices_modal", _params, socket) do
    {:noreply, assign(socket, show_actions_dropdown: false, show_add_devices_modal: true)}
  end

  # Handle close add devices modal
  @impl true
  def handle_event("close_add_devices_modal", _params, socket) do
    {:noreply, assign(socket, show_add_devices_modal: false, add_device_quantities: %{})}
  end

  # Handle adding devices event
  @impl true
  def handle_event("add_devices", params, socket) do
    Logger.info("Add devices event received with params: #{inspect(params)}")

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

    if map_size(add_quantities) > 0 do
      case Simulations.get_simulation(socket.assigns.simulation_id) do
        nil ->
          {:noreply, assign(socket, message: "Simulation not found", show_add_devices_modal: false)}

        simulation ->
          new_model_quantities =
            Enum.reduce(add_quantities, simulation.model_quantities, fn {model_id, add_count}, acc ->
              Map.put(acc, model_id, Map.get(acc, model_id, 0) + add_count)
            end)

          case Simulations.update_simulation(simulation.id, %{model_quantities: new_model_quantities}) do
            {:ok, updated_simulation} ->
              new_total_count = Simulation.device_count(updated_simulation)
              AppBackend.MQTT.Publisher.set_device_count(socket.assigns.simulation_id, new_total_count)
              SimulationState.update_device_count(socket.assigns.simulation_id, new_total_count)
              Phoenix.PubSub.broadcast(AppBackend.PubSub, "simulations", {:simulation_updated, updated_simulation})

              {:noreply, assign(socket,
                show_add_devices_modal: false,
                add_device_quantities: %{},
                message: "Added devices successfully!"
              )}

            {:error, changeset} ->
              {:noreply, assign(socket, message: "Failed to add devices: #{inspect(changeset.errors)}", show_add_devices_modal: false)}
          end
      end
    else
      {:noreply, assign(socket, message: "Please specify at least one device to add", show_add_devices_modal: false)}
    end
  end

  # Handle remove devices event
  @impl true
  def handle_event("remove_selected_devices", _params, socket) do
    selected_devices =
      socket.assigns.all_devices
      |> Enum.filter(fn device -> Map.get(device, "selected", false) end)

    if length(selected_devices) > 0 do
      case Simulations.get_simulation(socket.assigns.simulation_id) do
        nil ->
          {:noreply, assign(socket, message: "Simulation not found")}

        _simulation ->
          new_total_count = max(0, socket.assigns.device_count - length(selected_devices))
          AppBackend.MQTT.Publisher.set_device_count(socket.assigns.simulation_id, new_total_count)
          SimulationState.update_device_count(socket.assigns.simulation_id, new_total_count)

          {:noreply, assign(socket,
            show_actions_dropdown: false,
            message: "Removed #{length(selected_devices)} device(s)"
          )}
      end
    else
      {:noreply, assign(socket, show_actions_dropdown: false, message: "No devices selected")}
    end
  end

  # Handle selecting/deselecting a device row
  @impl true
  def handle_event("toggle_row", %{"id" => device_id}, socket) do
    updated_device_value_map =
      case Map.get(socket.assigns.device_value_map, device_id) do
        nil -> socket.assigns.device_value_map
        device ->
          updated_device = Map.put(device, "selected", !Map.get(device, "selected", false))
          SimulationState.update_device(
            socket.assigns.simulation_id,
            device_id,
            %{"selected" => updated_device["selected"]}
          )
          Map.put(socket.assigns.device_value_map, device_id, updated_device)
      end

    updated_all_devices = Enum.map(socket.assigns.all_devices, fn device ->
      if device["id"] == device_id do
        Map.get(updated_device_value_map, device_id, device)
      else
        device
      end
    end)

    paginated_list = paginate_list(updated_all_devices, socket.assigns.current_page, socket.assigns.page_size)

    {:noreply, assign(socket,
      device_value_map: updated_device_value_map,
      all_devices: updated_all_devices,
      device_value_list: paginated_list
    )}
  end

  # Handle show filters modal
  @impl true
  def handle_event("show_filters_modal", _params, socket) do
    {:noreply, assign(socket, show_filters_modal: true)}
  end

  # Handle close filters modal
  @impl true
  def handle_event("close_filters_modal", _params, socket) do
    {:noreply, assign(socket, show_filters_modal: false)}
  end

  # Handle clear filters
  @impl true
  def handle_event("clear_filters", _params, socket) do
    all_devices = Map.values(socket.assigns.original_device_value_map)
    paginated_list = paginate_list(all_devices, 1, socket.assigns.page_size)
    total_pages = max(1, ceil(length(all_devices) / socket.assigns.page_size))

    {:noreply, assign(socket,
      search_term: "",
      search_type: "contains",
      status_filter: "all",
      all_devices: all_devices,
      device_value_list: paginated_list,
      current_page: 1,
      total_pages: total_pages,
      total_devices: length(all_devices)
    )}
  end

  # Handle filtering
  @impl true
  def handle_event("apply_filters", params, socket) do
    search_term = params["search_term"] || ""
    search_type = params["search_type"] || "contains"
    status_filter = params["status_filter"] || "all"

    all_devices = Map.values(socket.assigns.original_device_value_map)
    filtered_devices = apply_filters(all_devices, search_term, search_type, status_filter)

    paginated_list = paginate_list(filtered_devices, 1, socket.assigns.page_size)
    total_pages = max(1, ceil(length(filtered_devices) / socket.assigns.page_size))

    {:noreply, assign(socket,
      search_term: search_term,
      search_type: search_type,
      status_filter: status_filter,
      all_devices: filtered_devices,
      device_value_list: paginated_list,
      current_page: 1,
      total_pages: total_pages,
      total_devices: length(filtered_devices),
      show_filters_modal: false
    )}
  end

  # Handle searching
  @impl true
  def handle_event("search_change", %{"value" => search_term}, socket) do
    all_devices = Map.values(socket.assigns.original_device_value_map)
    filtered_devices = apply_filters(all_devices, search_term, socket.assigns.search_type, socket.assigns.status_filter)

    paginated_list = paginate_list(filtered_devices, 1, socket.assigns.page_size)
    total_pages = max(1, ceil(length(filtered_devices) / socket.assigns.page_size))

    {:noreply, assign(socket,
      search_term: search_term,
      all_devices: filtered_devices,
      device_value_list: paginated_list,
      current_page: 1,
      total_pages: total_pages,
      total_devices: length(filtered_devices)
    )}
  end

  # Handle clear search
  @impl true
  def handle_event("clear_message", _params, socket) do
    {:noreply, assign(socket, message: nil)}
  end

  # Handle close dropdown
  @impl true
  def handle_event("close_dropdown", _params, socket) do
    {:noreply, assign(socket, show_actions_dropdown: false)}
  end

  # Prevent event propagation
  @impl true
  def handle_event("stop_propagation", _params, socket) do
    {:noreply, socket}
  end

  # Handle device count updated message
  @impl true
  def handle_info({:device_count_updated, sim_id, count}, socket) do
    if to_string(sim_id) == to_string(socket.assigns.simulation_id) do
      {:noreply, assign(socket,
        device_count: count,
        new_device_count: count,
        loading: false,
        message: "Device count updated to #{count}"
      )}
    else
      {:noreply, socket}
    end
  end

  # Handle device status updates
  @impl true
  def handle_info({:device_status_append, %{"simulation_id" => sim_id} = _entry}, socket) do
    if to_string(sim_id) == to_string(socket.assigns.simulation_id) do
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  # Handle device count error message
  @impl true
  def handle_info({:device_count_error, error_msg}, socket) do
    {:noreply, assign(socket, loading: false, message: error_msg)}
  end

  # Handle unrecognized messages
  @impl true
  def handle_info({{Tortoise, _client_id}, _ref, _result}, socket) do
    {:noreply, socket}
  end

  # Handle all other unrecognized messages
  @impl true
  def handle_info(msg, socket) do
    Logger.debug("[DeviceControlLive] Unhandled message: #{inspect(msg)}")
    {:noreply, socket}
  end

  # Helper functions

  defp paginate_list(list, page, page_size) do
    offset = (page - 1) * page_size
    list |> Enum.drop(offset) |> Enum.take(page_size)
  end

  defp apply_filters(devices, search_term, search_type, status_filter) do
    devices
    |> filter_by_search(search_term, search_type)
    |> filter_by_status(status_filter)
    |> Enum.sort_by(& &1["id"])
  end

  defp filter_by_search(devices, "", _search_type), do: devices
  defp filter_by_search(devices, search_term, search_type) do
    search_lower = String.downcase(search_term)

    Enum.filter(devices, fn device ->
      searchable_fields = [
        to_string(device["id"]),
        device["location"] || "",
        device["type"] || "",
        device["status"] || ""
      ]

      Enum.any?(searchable_fields, fn field ->
        field_lower = String.downcase(field)
        case search_type do
          "contains" -> String.contains?(field_lower, search_lower)
          "starts_with" -> String.starts_with?(field_lower, search_lower)
          "ends_with" -> String.ends_with?(field_lower, search_lower)
          _ -> String.contains?(field_lower, search_lower)
        end
      end)
    end)
  end

  defp filter_by_status(devices, "all"), do: devices
  defp filter_by_status(devices, "online") do
    Enum.filter(devices, fn device ->
      String.contains?(device["status"] || "", "Online")
    end)
  end
  defp filter_by_status(devices, "offline") do
    Enum.filter(devices, fn device ->
      String.contains?(device["status"] || "", "Offline")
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

      <div class="mb-4">
        <div class="text-white text-lg font-medium">
          Number of Devices: <span class="text-blue-400 font-bold">{@device_count}</span>
        </div>
      </div>

      <div class="flex justify-between items-center mb-4">
        <div class="flex items-center gap-4">
          <h2 class="text-white font-semibold">Devices:</h2>

          <div class="relative">
            <input
              type="text"
              placeholder="Search devices..."
              value={@search_term}
              phx-change="search_change"
              phx-debounce="150"
              class="pl-10 pr-4 py-2 bg-gray-700 text-white border border-gray-600 rounded-md w-80 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 transition-all"
            />
            <div class="absolute left-3 top-1/2 transform -translate-y-1/2 text-gray-400">
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                <circle cx="11" cy="11" r="8"></circle>
                <path d="m21 21-4.35-4.35"></path>
              </svg>
            </div>
          </div>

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

          <div class="text-white text-sm">
            Showing <strong>{@total_devices}</strong> of <strong>{@device_count}</strong> devices
          </div>
        </div>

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

            <form phx-submit="apply_filters">
              <div class="space-y-4">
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

      <div class="flex justify-between items-center mb-6">
        <button
          phx-click="prev_page"
          disabled={@current_page == 1}
          class="flex items-center gap-2 px-4 py-2 text-sm font-medium text-white border border-gray-600 rounded-lg hover:bg-gray-600 hover:border-gray-500 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 focus:ring-offset-gray-800 disabled:bg-transparent disabled:text-gray-500 disabled:border-gray-700 disabled:cursor-not-allowed transition-all duration-200"
        >
          <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7"/>
          </svg>
          Previous
        </button>

        <div class="flex items-center gap-6">
          <span class="text-sm font-medium text-gray-300">
            Page <%= @current_page %> of <%= @total_pages %>
            (Showing {(@current_page - 1) * @page_size + 1}-{min(@current_page * @page_size, @total_devices)} of {@total_devices})
          </span>
        </div>

        <button
          phx-click="next_page"
          disabled={@current_page == @total_pages}
          class="flex items-center gap-2 px-4 py-2 text-sm font-medium text-white border border-gray-600 rounded-lg hover:bg-gray-600 hover:border-gray-500 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 focus:ring-offset-gray-800 disabled:bg-transparent disabled:text-gray-500 disabled:border-gray-700 disabled:cursor-not-allowed transition-all duration-200"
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
                <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600"><%= entry["location"] %></td>
                <td class="px-4 py-3 text-sm text-white border-r border-gray-600"><%= entry["status"] %></td>
                <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600"><%= entry["battery"] %></td>
                <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600"><%= entry["frequency"] %></td>
                <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600"><%= entry["type"] %></td>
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
