defmodule AppWeb.DeviceControlLive do
  @moduledoc """
  MQTT Handler receives data from MQTT topic iot/devices
  Handler processes the data and broadcasts it to Phoenix PubSub channel "device_updates"
  LiveView subscribes to the PubSub channel "device_updates"
  LiveView receives the data and updates the UI
  """

  use AppWeb, :live_view
  alias AppBackend.Simulations.Simulation
  require Logger

  @impl true
  def mount(%{"sim" => simulation_id}, session, socket) do
    if connected?(socket) do
      # Subscribe only to this simulation's updates
      Phoenix.PubSub.subscribe(AppBackend.PubSub, "device_updates:#{simulation_id}")
      Logger.info("[DeviceControlLive] Subscribing to device_updates:#{simulation_id}")
    end

    current_user = get_current_user(session)
    simulation_state = load_simulation_state(simulation_id)

    Logger.info("Mounting DeviceControlLive for simulation_id=#{simulation_id} with state=#{inspect(simulation_state)}")

    {:ok,
     assign(socket,
       simulation_id: simulation_id,
       device_count: simulation_state.device_count,
       device_status: simulation_state.device_status,
       new_device_count: simulation_state.device_count,
       loading: false,
       message: nil,
       current_user: current_user
     )}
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

  @impl true
  def handle_event("logout", _params, socket) do
    {:noreply,
     socket
     |> put_flash(:info, "You have been logged out")
     |> redirect(to: "/login")}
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

      trimmed_status =
        if length(updated_status) > 200 do
          Enum.take(updated_status, -200)
        else
          updated_status
        end

      {:noreply, assign(socket, device_status: trimmed_status)}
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

  @impl true
  def render(assigns) do
    ~H"""
    <div style="padding: 16px; font-family: system-ui, Arial, sans-serif;">
      <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 20px;">
        <h1>Device Control</h1>
        <div>
          <span style="margin-right: 15px;">Welcome, <%= @current_user.username %>!</span>
          <a href="/simulations" style="margin-right: 15px; padding: 8px 16px; background: #6c757d; color: white; text-decoration: none; border-radius: 4px;">Manage Simulations</a>
          <button phx-click="logout" style="color: #666; text-decoration: none; background: none; border: none; cursor: pointer;">Logout</button>
        </div>
      </div>

      <%= if @message do %>
        <div style="margin: 8px 0; padding: 8px; border: 1px solid #999; background: #eef;">
          <span><%= @message %></span>
          <button phx-click="clear_message" style="margin-left: 8px;">clear</button>
        </div>
      <% end %>

      <div style="margin: 12px 0;">
        <strong>Current Devices:</strong> <%= @device_count %>
      </div>

      <div>
        <div style="background:#f7f7f7; padding:8px; border:1px solid #ddd; min-height:280px; overflow:auto;">
          <ul style="list-style:none; margin:0; padding:0;">
            <%= for {entry, index} <- Enum.with_index(@device_status) do %>
              <li style={"padding:4px 0; border-bottom:1px solid #eee; background: #{if rem(index, 2) == 0, do: "#f9f9f9", else: "white"};"} >
                <code>
                  <%= if is_map(entry) do %>
                    Device <%= entry["id"] || entry[:id] %>: <%= entry["value"] || entry[:value] %>
                  <% else %>
                    <%= inspect(entry) %>
                  <% end %>
                </code>
              </li>
            <% end %>
          </ul>
        </div>
      </div>
    </div>
    """
  end
end
