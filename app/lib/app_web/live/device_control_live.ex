defmodule AppWeb.DeviceControlLive do
  use AppWeb, :live_view
  alias AppBackend.Simulations
  alias AppBackend.Simulations.Simulation
  alias AppBackend.RunningSimulations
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

    current_user = socket.assigns.current_user
    # Load simulation state from database
    simulation_state = load_simulation_state(current_user)

    active_simulation =
      case RunningSimulations.get_running_simulation_id(current_user.id) do
        nil -> nil
        sim_id -> Simulations.get_simulation(current_user.id, sim_id)
      end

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

    {:ok, assign(socket,
      configured_device_count: simulation_state.device_count,
      device_count: simulation_state.device_count,
      device_status: simulation_state.device_status,
      new_device_count: simulation_state.device_count,
      loading: false,
      message: nil,
      current_user: current_user,
      device_table_headers: device_table_headers,
      device_value_map: %{},
      device_value_list: [],
      active_simulation: active_simulation
    )}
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
        RunningSimulations.set_running_simulation(socket.assigns.current_user.id, :manual)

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
    RunningSimulations.stop_running_simulation(socket.assigns.current_user.id)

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
    # Stop any running simulation for this user
    RunningSimulations.stop_running_simulation(socket.assigns.current_user.id)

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
      # message: "Device count updated to #{count}",
      message: "Simulation stopped successfully."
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

  @impl true
    def handle_info({:device_value_append, entry}, socket) do
      # add current timestamp to entry when value is updated
      entry =
        entry
        |> Map.put("selected", Map.get(entry, "selected", false))
        |> Map.put("last_updated", DateTime.utc_now() |> Calendar.strftime("%Y-%m-%d %H:%M:%S"))

      device_value_map = Map.put(socket.assigns.device_value_map, entry["id"], entry)
      device_value_list =
        device_value_map
        |> Map.values()
        |> Enum.sort_by(& &1["id"])
        |> Enum.take(-200)  # Keep last 200 devices

      {:noreply,
        assign(socket,
          device_value_map: device_value_map,
          device_value_list: device_value_list
        )}
    end

  @impl true
  def handle_event("toggle_row", %{"id" => id}, socket) do
    device_value_map = socket.assigns.device_value_map

    updated_map =
      Map.update(device_value_map, id, %{"id" => id, "selected" => true}, fn entry ->
        Map.merge(entry, %{"selected" => !Map.get(entry, "selected", false)})
      end)

    device_value_list = Map.values(updated_map)

    {:noreply,
      assign(socket,
        device_value_map: updated_map,
        device_value_list: device_value_list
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
  def handle_event("start_simulation", %{"count" => count_str}, socket) do
    case Integer.parse(count_str) do
      {count, ""} when count >= 0 ->
        RunningSimulations.set_running_simulation(socket.assigns.current_user.id, :manual)

        case AppBackend.MQTTPublisher.set_device_count(count) do
          {:ok, :published} ->
            {:noreply,
            assign(socket,
              active_simulation: %{id: :manual, device_count: count},
              message: "Simulation started with #{count} devices!"
            )}

          {:error, reason} ->
            {:noreply, assign(socket, message: "Failed to start simulation: #{inspect(reason)}")}
        end

      _ ->
        {:noreply, assign(socket, message: "Invalid device count")}
    end
  end

  @impl true
  def handle_event("stop_simulation", _params, socket) do
    RunningSimulations.stop_running_simulation(socket.assigns.current_user.id)

    case AppBackend.MQTTPublisher.set_device_count(0) do
      {:ok, :published} ->
        {:noreply,
         assign(socket,
           active_simulation: nil,
           message: "Simulation stopped!"
         )}

      {:error, reason} ->
        {:noreply, assign(socket, message: "Failed to stop simulation: #{inspect(reason)}")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div>
      <h1 style="margin-bottom: 40px">🛠 CONTROL PANEL</h1>

      <%!-- CODE FOR INITIAL TESTING PURPOSES STARTS HERE --%>
      <%= if @message do %>
        <div style="margin: 8px 0; padding: 8px; border: 1px solid #999; background: #eef; display: flex; justify-content: space-between; align-items: center;">
          <div style="color: #000000ff"><%= @message %></div>
          <button phx-click="clear_message">clear</button>
        </div>
      <% end %>
      <div style="margin: 12px 0;">
        <label>Number of Devices:</label>
        <form phx-change="update_count_input" style="display:inline-block; margin-left:8px;">
          <input name="value" type="number" min="0" max="100" value={@configured_device_count}
                style="width: 80px;" />
        </form>
        <button phx-click="start_simulation" phx-value-count={@new_device_count} disabled={@loading}>
          <%= if @loading, do: "Starting Simulation...", else: "Start Simulation" %>
        </button>
        <button phx-click="stop_simulation">Stop Simulation</button>
      </div>
      <%!-- CODE FOR INITIAL TESTING PURPOSES ENDS HERE --%>

      <h2>Devices:</h2>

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
    """
  end
end
