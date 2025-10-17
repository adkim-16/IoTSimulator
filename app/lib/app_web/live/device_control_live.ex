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

    {:ok,
      assign(socket,
        simulation_id: simulation_id,
        device_count: simulation_state.device_count,
        device_status: simulation_state.device_status,
        new_device_count: simulation_state.device_count,
        loading: false,
        message: nil,
        device_table_headers: device_table_headers,
        device_value_map: device_value_map,
        device_value_list: device_value_list
      )}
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

      {:noreply,
        assign(socket,
          device_value_map: device_value_map,
          device_value_list: device_value_list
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
    <div>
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
