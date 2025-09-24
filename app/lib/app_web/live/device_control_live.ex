defmodule AppWeb.DeviceControlLive do
  use AppWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to Phoenix PubSub for real-time updates
      Phoenix.PubSub.subscribe(AppBackend.PubSub, "device_updates")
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
      device_count: 0,
      device_status: [],
      new_device_count: 0,
      loading: false,
      message: nil,
      device_table_headers: device_table_headers,
      device_value_map: %{},
      device_value_list: []
    )}
  end

  @impl true
  def handle_event("set_device_count", %{"count" => count_str} = _params, socket) do
    case Integer.parse(count_str) do
      {count, ""} when count >= 0 ->
        socket = assign(socket, loading: true, message: "Sending set_device_count...")

        case AppBackend.MQTTPublisher.set_device_count(count) do
          {:ok, :published} ->
            {:noreply, assign(socket, new_device_count: count, message: "Command sent. Waiting for simulator...")}
          {:error, reason} ->
            {:noreply, assign(socket, loading: false, message: "Failed to publish: #{inspect(reason)}")}
        end

      _ ->
        {:noreply, assign(socket, message: "Invalid count")}
    end
  end

  @impl true
  def handle_event("reset_device_count", _params, socket) do
    socket = assign(socket, loading: true, message: "Sending reset_device_count...")

    case AppBackend.MQTTPublisher.set_device_count(0) do
      {:ok, :published} ->
        {:noreply, assign(socket, new_device_count: 0, message: "Reset command sent. Waiting for simulator...")}
      {:error, reason} ->
        {:noreply, assign(socket, loading: false, message: "Failed to publish reset: #{inspect(reason)}")}
    end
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
  # refresh_status removed; we stream live telemetry so a manual refresh isn't needed

  @impl true
  def handle_event("clear_message", _params, socket) do
    {:noreply, assign(socket, message: nil)}
  end

  @impl true
  def handle_info({:device_count_updated, count}, socket) do
    message =
      if count == 0 do
        "Simulation stopped"
      else
        "Device count updated to #{count}"
      end

    {:noreply, assign(socket,
      device_count: count,
      new_device_count: count,
      loading: false,
      message: message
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
    new_status = socket.assigns.device_status ++ [entry]
    trimmed = if length(new_status) > 200 do
      Enum.take(new_status, -200)
    else
      new_status
    end

    {:noreply, assign(socket,
      device_status: trimmed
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
      device_value_list = Map.values(device_value_map)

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
      Map.update!(device_value_map, id, fn entry ->
        Map.put(entry, "selected", !entry["selected"])
      end)

    device_value_list = Map.values(updated_map)

    {:noreply,
      assign(socket,
        device_value_map: updated_map,
        device_value_list: device_value_list
      )}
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
          <input name="value" type="number" min="0" max="100" value={@new_device_count}
                style="width: 80px;" />
        </form>
        <button phx-click="set_device_count" phx-value-count={@new_device_count} disabled={@loading}>
          <%= if @loading, do: "Starting Simulation...", else: "Start Simulation" %>
        </button>
        <button phx-click="reset_device_count">Stop Simulation</button>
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
                  <%!-- CHECKBOX DOESN'T WORK YET, WILL CLEAR TABLE IF YOU INTERACT WITH IT LOL --%>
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
