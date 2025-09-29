defmodule AppWeb.DeviceControlLive do
  use AppWeb, :live_view
  alias AppBackend.Simulations.Simulation
#MQTT Handler receives data from MQTT topic iot/devices
#Handler processes the data and broadcasts it to Phoenix PubSub channel "device_updates"
#LiveView subscribes to the PubSub channel "device_updates"
#LiveView receives the data and updates the UI
  @impl true
  def mount(params, session, socket) do
    if connected?(socket) do
      # Subscribe to Phoenix PubSub for real-time updates
      # this is a phoneix pubsub channel name used for communication with live view server
      Phoenix.PubSub.subscribe(AppBackend.PubSub, "device_updates")
    end

    # Get current user from session
    current_user = get_current_user(session)

    # Load simulation state from database
    simulation_state = load_simulation_state(current_user)

    {:ok, assign(socket,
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
defp load_simulation_state(user) do
  case AppBackend.RunningSimulations.get_running_simulation_id(user.id) do
    nil -> %{device_count: 0, device_status: []}
    simulation_id ->
      case AppBackend.Simulations.get_simulation(user.id, simulation_id) do
        nil -> %{device_count: 0, device_status: []}
        simulation -> %{device_count: Simulation.device_count(simulation), device_status: []}
      end
  end
end


# right now when sim is stopped  and you view the devices page, you will see device count as 0, since that is the command that is sent to the mqtt broker to stop sim
#next steps is to be able to show the last vaalues that was displayed when sim was running
# when the devices are spawning, the ids should be in order, rightn now its random
# add some functoinaltiy where you can view simulation data in stopped or running state from simulations page
# the reloading with stop sim is buggy right now, have to manually refresh
# add  a button to view simulation data in stopped or running state from simulations page, right not its there for running
# I need to reference the endpoint devices/ simulation_id to be able to get the simulation facts from the database





  @impl true
  def handle_event("set_device_count", %{"count" => count_str} = _params, socket) do
    case Integer.parse(count_str) do
      {count, ""} when count >= 0 ->
        socket = assign(socket, loading: true, message: "Sending set_device_count...")

        # Save to database
        AppBackend.Simulations.set_simulation(socket.assigns.current_user.id, count)

        case AppBackend.MQTTPublisher.set_device_count(count) do
          {:ok, :published} ->
            {:noreply, assign(socket,
              new_device_count: count,
              device_count: count,
              message: "Command sent. Waiting for simulator..."
            )}
          {:error, reason} ->
            {:noreply, assign(socket, loading: false, message: "Failed to publish: #{inspect(reason)}")}
        end

      _ ->
        {:noreply, assign(socket, message: "Invalid count")}
    end
  end

  @impl true
  def handle_event("test_click", _params, socket) do
    # SIMPLE TEST: Just a basic click test
    {:noreply, assign(socket,
      message: "SIMPLE TEST CLICK WORKED!",
      loading: false
    )}
  end

  @impl true
  def handle_event("update_count_input", %{"value" => count_str}, socket) do
    case Integer.parse(count_str) do
      {count, ""} when count >= 0 ->
        {:noreply, assign(socket, new_device_count: count)}
      _ ->
        {:noreply, assign(socket, new_device_count: 0)}
    end
  end

  @impl true
  def handle_event("reset_device_count", _params, socket) do
    # Stop simulation in database
    AppBackend.Simulations.stop_simulation(socket.assigns.current_user.id)

    case AppBackend.MQTTPublisher.set_device_count(0) do
      {:ok, :published} ->
        {:noreply, assign(socket,
          device_count: 0,
          new_device_count: 0,
          device_status: [],
          message: "Simulation stopped"
        )}
      {:error, reason} ->
        {:noreply, assign(socket, message: "Failed to stop simulation: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("clear_message", _params, socket) do
    {:noreply, assign(socket, message: nil)}
  end

  @impl true
  def handle_event("logout", _params, socket) do
    # Clear the session and redirect to login
    {:noreply,
     socket
     |> put_flash(:info, "You have been logged out")
     |> redirect(to: "/login")}
  end

  @impl true
  def handle_info({:device_count_updated, count}, socket) do
    {:noreply, assign(socket,
      device_count: count,
      new_device_count: count,
      loading: false,
      message: "Device count updated to #{count}"
    )}
  end

  # Ignore async Tortoise ack
  @impl true
  def handle_info({{Tortoise, _client_id}, _ref, _result}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info({:device_count_error, error_msg}, socket) do
    {:noreply, assign(socket,
      loading: false,
      message: error_msg
    )}
  end

  @impl true
  def handle_info({:device_status_updated, device_status}, socket) do
    {:noreply, assign(socket,
      device_status: device_status,
      loading: false,
      message: "Device status updated"
    )}
  end

  @impl true
  def handle_info({:device_status_append, entry}, socket) do
    # Add debug logging
    require Logger
    Logger.info("[LiveView] Received device status: #{inspect(entry)}")

    # Update device in place - maintain position
    updated_status = update_device_in_place(socket.assigns.device_status, entry)

    Logger.info("[LiveView] Updated device count: #{length(updated_status)}")

    # Keep only the last 200 entries to prevent memory issues
    trimmed_status = if length(updated_status) > 200 do
      Enum.take(updated_status, -200)
    else
      updated_status
    end

    {:noreply, assign(socket,
      device_status: trimmed_status
    )}
  end

  # Helper function to update device in place - maintains position
  defp update_device_in_place(device_status, %{"id" => device_id} = new_entry) do
    # Find the index of existing device with same ID
    existing_index = Enum.find_index(device_status, fn entry ->
      case entry do
        %{"id" => id} -> id == device_id
        %{id: id} -> id == device_id
        _ -> false
      end
    end)

    case existing_index do
      nil ->
        # Device doesn't exist, add it to the end
        device_status ++ [new_entry]
      index ->
        # Device exists, update it in place
        List.replace_at(device_status, index, new_entry)
    end
  end

  defp update_device_in_place(device_status, entry) do
    # If no ID, just append
    device_status ++ [entry]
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
       <!-- <strong>Device Status (Last 200 entries)</strong> -->
        <div style="background:#f7f7f7; padding:8px; border:1px solid #ddd; min-height:280px; overflow:auto;">
          <ul style="list-style:none; margin:0; padding:0;">
            <%= for {entry, index} <- Enum.with_index(@device_status) do %>
              <li style={"padding:4px 0; border-bottom:1px solid #eee; background: #{if rem(index, 2) == 0, do: "#f9f9f9", else: "white"};"}>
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
