defmodule AppWeb.DeviceControlLive do
  use AppWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to Phoenix PubSub for real-time updates
      Phoenix.PubSub.subscribe(AppBackend.PubSub, "device_updates")
    end

    {:ok, assign(socket,
      device_count: 0,
      device_status: [],
      new_device_count: 0,
      loading: false,
      message: nil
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
  def render(assigns) do
    ~H"""
    <div style="padding: 16px; font-family: system-ui, Arial, sans-serif;">
      <h1>Device Control</h1>

      <%= if @message do %>
        <div style="margin: 8px 0; padding: 8px; border: 1px solid #999; background: #eef;">
          <span><%= @message %></span>
          <button phx-click="clear_message" style="margin-left: 8px;">clear</button>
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

      <div style="margin: 12px 0;">
        <strong>Current Devices:</strong> <%= @device_count %>
      </div>

      <div>
        <div style="background:#f7f7f7; padding:8px; border:1px solid #ddd; min-height:280px; overflow:auto;">
          <ul style="list-style:none; margin:0; padding:0;">
            <%= for entry <- @device_status do %>
              <li style="padding:4px 0; border-bottom:1px solid #eee;">
                <code>
                  <%= if is_map(entry) do %>
                    id=<%= entry["id"] || entry[:id] %> value=<%= entry["value"] || entry[:value] %>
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
