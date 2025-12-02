defmodule AppWeb.DeviceControlLive do
  @moduledoc """
  Main LiveView for device control interface.
  Delegates to specialized modules for filtering, pagination, and device operations.
  """

  use AppWeb, :live_view
  alias AppWeb.DeviceControlLive.{Filters, Pagination, DeviceOperations, State}
  alias AppBackend.SystemMetrics
  alias AppBackend.Simulations.SimulationState

  alias AppWeb.DeviceControlLive.{
    Toolbar,
    FilterModal,
    DeviceTable,
    PaginationControls,
    AddDevicesModal,
    FrequencyModal
  }

  require Logger

  @page_size 30
  @cpu_update_interval 2000

  @impl true
  def mount(%{"sim" => simulation_id}, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(AppBackend.PubSub, "simulation_state:#{simulation_id}")
      Phoenix.PubSub.subscribe(AppBackend.PubSub, "simulations")
      Phoenix.PubSub.subscribe(AppBackend.PubSub, "device_updates:#{simulation_id}")
      Logger.info("[DeviceControlLive] Subscribing to simulation_state:#{simulation_id}")
      Logger.info("[DeviceControlLive] Subscribing to device_updates:#{simulation_id}")
      schedule_cpu_update()
    end

    # Always load fresh state from SimulationState GenServer when mounting
    # This ensures we get the latest values when navigating back to the page
    initial_state = State.load_initial_state(simulation_id)
    device_models = State.load_device_models(simulation_id)

    socket =
      State.initialize_socket(socket, simulation_id, initial_state, device_models, @page_size)
      |> assign(
        cpu_utilization: SystemMetrics.get_cpu_utilization(),
        ram_utilization: SystemMetrics.get_ram_utilization(),
        latency_ms: SystemMetrics.get_message_latency(simulation_id),
        messages_per_second: SystemMetrics.get_messages_per_second(simulation_id),
        page_visible: true,
        current_simulation_id: simulation_id,
        show_frequency_modal: false,
        frequency_input: "",
        control_command: "",
        control_value: ""
      )

    Logger.info("[DeviceControlLive] Mounted with #{length(initial_state.device_value_list)} devices")
    {:ok, socket}
  end

  # PubSub message handlers
  @impl true
  def handle_info({:device_updated, device_id, updated_device}, socket) do
    if socket.assigns.page_visible do
      {:noreply, State.update_single_device(socket, device_id, updated_device)}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:state_updated, new_state}, socket) do
    if socket.assigns.page_visible do
      {:noreply, State.handle_full_state_update(socket, new_state)}
    else
      {:noreply, socket}
    end
  end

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
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:device_status_append, %{"simulation_id" => sim_id}}, socket) do
    if to_string(sim_id) == to_string(socket.assigns.simulation_id) do
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:device_count_error, error_msg}, socket) do
    {:noreply, assign(socket, loading: false, message: error_msg)}
  end

  @impl true
  def handle_info({{Tortoise, _client_id}, _ref, _result}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info(:update_cpu, socket) do
    cpu_utilization = SystemMetrics.get_cpu_utilization()
    ram_utilization = SystemMetrics.get_ram_utilization()
    latency_ms = SystemMetrics.get_message_latency(socket.assigns.simulation_id)
    messages_per_second = SystemMetrics.get_messages_per_second(socket.assigns.simulation_id)
    schedule_cpu_update()
    {:noreply, assign(socket, 
      cpu_utilization: cpu_utilization, 
      ram_utilization: ram_utilization,
      latency_ms: latency_ms,
      messages_per_second: messages_per_second
    )}
  end

  @impl true
  def handle_info({:simulation_status_changed, _simulation_id, _status}, socket) do
    {:noreply, State.update_running_simulations(socket)}
  end

  @impl true
  def handle_info({:device_control_ack, device_id, ack_data}, socket) do
    Logger.info("[DeviceControlLive] Received control ACK from device #{device_id}: #{inspect(ack_data)}")

    status = Map.get(ack_data, "status", "unknown")
    message_text = Map.get(ack_data, "message", "")
    command = Map.get(ack_data, "command", %{})

    # Check if this is a reset command
    is_reset = is_map(command) && Map.get(command, "command") == "reset"

    message = case status do
      "ok" when is_reset ->
        "✓ Device #{device_id} reset successfully"
      "ok" ->
        "✓ Device #{device_id}: #{message_text}"
      "error" ->
        "✗ Device #{device_id} error: #{Map.get(ack_data, "error", Map.get(ack_data, "message", "Unknown error"))}"
      "success" ->
        "✓ Device #{device_id}: #{message_text}"
      _ ->
        "Device #{device_id}: #{status}"
    end

    {:noreply, assign(socket, message: message)}
  end

  @impl true
  def handle_info(msg, socket) do
    Logger.debug("[DeviceControlLive] Unhandled message: #{inspect(msg)}")
    {:noreply, socket}
  end

  defp schedule_cpu_update do
    Process.send_after(self(), :update_cpu, @cpu_update_interval)
  end

  # Event handlers - Pagination
  @impl true
  def handle_event("next_page", _params, socket) do
    {:noreply, Pagination.next_page(socket)}
  end

  @impl true
  def handle_event("prev_page", _params, socket) do
    {:noreply, Pagination.prev_page(socket)}
  end

  # Event handlers - Filtering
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
    {:noreply, Filters.clear_filters(socket)}
  end

  @impl true
  def handle_event("apply_filters", params, socket) do
    {:noreply, Filters.apply_filters(socket, params)}
  end

  @impl true
  def handle_event("search_change", %{"value" => search_term}, socket) do
    {:noreply, Filters.update_search(socket, search_term)}
  end

  @impl true
  def handle_event("search_change", %{"search_term" => search_term}, socket) do
    {:noreply, Filters.update_search(socket, search_term)}
  end

  # Event handlers - Device Operations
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
    {:noreply, DeviceOperations.add_devices(socket, params)}
  end


  @impl true
  def handle_event("remove_selected_devices", _params, socket) do
    {:noreply, DeviceOperations.remove_selected_devices(socket)}
  end

  @impl true
  def handle_event("toggle_row", %{"id" => device_id}, socket) do
    {:noreply, DeviceOperations.toggle_device_selection(socket, device_id)}
  end

  @impl true
  def handle_event("select_all", _params, socket) do
    {:noreply, DeviceOperations.select_all(socket)}
  end

  @impl true
  def handle_event("deselect_all", _params, socket) do
    {:noreply, DeviceOperations.deselect_all(socket)}
  end

  # Event handlers - UI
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
  def handle_event("navigate_simulation", %{"simulation_id" => simulation_id_param}, socket) do
    simulation_id = (simulation_id_param || "") |> String.trim()
    current_simulation_id = to_string(socket.assigns.simulation_id)

    cond do
      simulation_id == "" -> {:noreply, socket}
      simulation_id == current_simulation_id -> {:noreply, socket}
      true -> {:noreply, push_navigate(socket, to: ~p"/simulations/#{simulation_id}/devices")}
    end
  end

  @impl true
  def handle_event("page_visibility_change", %{"visible" => visible}, socket) do
    socket = assign(socket, page_visible: visible)

    socket =
      if visible do
        # Page became visible, refresh state from SimulationState GenServer to get latest values
        latest_state_result = SimulationState.get_state(socket.assigns.simulation_id)

        case latest_state_result do
          state when is_map(state) ->
            # Got state map directly - refresh from it
            socket
            |> State.handle_full_state_update(state)
            |> assign(
              cpu_utilization: SystemMetrics.get_cpu_utilization(), 
              ram_utilization: SystemMetrics.get_ram_utilization(),
              latency_ms: SystemMetrics.get_message_latency(socket.assigns.simulation_id),
              messages_per_second: SystemMetrics.get_messages_per_second(socket.assigns.simulation_id)
            )

          {:error, _} ->
            # State not found, try loading initial state
            initial_state = State.load_initial_state(socket.assigns.simulation_id)
            socket
            |> State.handle_full_state_update(initial_state)
            |> assign(
              cpu_utilization: SystemMetrics.get_cpu_utilization(), 
              ram_utilization: SystemMetrics.get_ram_utilization(),
              latency_ms: SystemMetrics.get_message_latency(socket.assigns.simulation_id),
              messages_per_second: SystemMetrics.get_messages_per_second(socket.assigns.simulation_id)
            )

          _ ->
            # Unknown format, keep current state
            socket
            |> assign(
              cpu_utilization: SystemMetrics.get_cpu_utilization(), 
              ram_utilization: SystemMetrics.get_ram_utilization(),
              latency_ms: SystemMetrics.get_message_latency(socket.assigns.simulation_id),
              messages_per_second: SystemMetrics.get_messages_per_second(socket.assigns.simulation_id)
            )
        end
      else
        # Page became hidden, just update the flag (don't process updates while hidden)
        socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("save_simulation", _params, socket) do
    {:noreply, DeviceOperations.save_simulation(socket)}
  end

  # @impl true
  # def handle_event("toggle_on", _params, socket) do
  #   status = Jason.encode!("on")
  #   DeviceOperations.toggle_devices(socket, status)
  #   socket = assign(socket, show_actions_dropdown: false)
  #   {:noreply, socket}
  # end

  #   @impl true
  # def handle_event("toggle_off", _params, socket) do
  #   status = Jason.encode!("off")
  #   DeviceOperations.toggle_devices(socket, status)
  #   socket = assign(socket, show_actions_dropdown: false)
  #   {:noreply, socket}
  # end

  @impl true
  def handle_event("toggle_on", _params, socket) do
    {:noreply,
    socket
    |> assign(show_actions_dropdown: false)
    |> DeviceOperations.toggle_devices(:on)}
  end

  @impl true
  def handle_event("toggle_off", _params, socket) do
    {:noreply,
    socket
    |> assign(show_actions_dropdown: false)
    |> DeviceOperations.toggle_devices(:off)}
  end

  @impl true
  def handle_event("configure_frequency", %{"seconds" => seconds_str}, socket) do
    case Integer.parse(seconds_str) do
      {seconds, ""} when seconds > 0 ->
        {:noreply,
        socket
        |> assign(show_actions_dropdown: false, show_frequency_modal: false, frequency_input: "")
        |> DeviceOperations.configure_frequency(seconds)}

      _ ->
        {:noreply,
        assign(socket,
          message: "Invalid frequency value",
          show_frequency_modal: false,
          frequency_input: ""
        )}
    end
  end

  @impl true
  def handle_event("reset_devices", _params, socket) do
    {:noreply,
    socket
    |> assign(show_actions_dropdown: false)
    |> DeviceOperations.reset_devices()}
  end

  @impl true
  def handle_event("show_frequency_modal", _params, socket) do
    {:noreply,
    socket
    |> assign(show_frequency_modal: true, show_actions_dropdown: false)
    |> assign(frequency_input: "")}  # initialize input
  end

  @impl true
  def handle_event("close_frequency_modal", _params, socket) do
    {:noreply,
    socket
    |> assign(show_frequency_modal: false)
    |> assign(frequency_input: "")}  # reset input
  end

  # @impl true
  # def handle_event("send_control_message", params, socket) do
  #   command = Map.get(params, "command", "") |> String.trim()
  #   value = Map.get(params, "value", "") |> String.trim()

  #   if command == "" do
  #     {:noreply, assign(socket, message: "Please enter a command")}
  #   else
  #     payload = %{
  #       "command" => command,
  #       "value" => value,
  #       "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
  #     }

  #     updated_socket = DeviceOperations.send_control_message(socket, payload)

  #     {:noreply, assign(updated_socket, show_frequency_modal: false, control_command: "", control_value: "")}
  #   end
  # end

  @impl true
  def handle_event("send_control_message", params, socket) do
    command = Map.get(params, "command", "") |> String.trim()
    value = Map.get(params, "value", "") |> String.trim()

    if command == "" do
      {:noreply, assign(socket, message: "Please enter a command")}
    else
      payload = %{
        "command" => command,
        "value" => value,
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
      }

      updated_socket = DeviceOperations.send_control_message(socket, payload)

      {:noreply, assign(updated_socket, show_frequency_modal: false, control_command: "", control_value: "")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div id="device-control-page" phx-hook="PageVisibility" phx-click="close_dropdown">
      <Toolbar.render
        search_term={@search_term}
        total_devices={@total_devices}
        device_count={@device_count}
        show_actions_dropdown={@show_actions_dropdown}
        message={@message}
        cpu_utilization={@cpu_utilization}
        ram_utilization={@ram_utilization}
        latency_ms={@latency_ms}
        messages_per_second={@messages_per_second}
        running_simulations={@running_simulations}
        current_simulation_id={@simulation_id}
      />

      <FilterModal.render
        show_filters_modal={@show_filters_modal}
        search_term={@search_term}
        search_type={@search_type}
        status_filter={@status_filter}
        type_filter={@type_filter}
        location_filter={@location_filter}
        all_devices={@original_device_value_map}
      />

      <DeviceTable.render
        device_table_headers={@device_table_headers}
        device_value_list={@device_value_list}
      />

      <PaginationControls.render
        current_page={@current_page}
        total_pages={@total_pages}
        page_size={@page_size}
        total_devices={@total_devices}
      />

      <AddDevicesModal.render
        show_add_devices_modal={@show_add_devices_modal}
        device_models={@device_models}
        add_device_quantities={@add_device_quantities}
      />

      <FrequencyModal.render
        show_frequency_modal={@show_frequency_modal}
        frequency_input={@frequency_input}
      />
    </div>
    """
  end
end
