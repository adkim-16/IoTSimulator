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
  def handle_event("refresh_status", _params, socket) do
    socket = assign(socket, loading: true, message: "Requesting current count...")

    case AppBackend.MQTTPublisher.get_device_count() do
      {:ok, :published} ->
        {:noreply, assign(socket, message: "Request sent. Waiting for simulator...")}
      {:error, reason} ->
        {:noreply, assign(socket, loading: false, message: "Failed to request: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("clear_message", _params, socket) do
    {:noreply, assign(socket, message: nil)}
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
          <%= if @loading, do: "Updating...", else: "Update" %>
        </button>
        <button phx-click="refresh_status">Refresh</button>
        <button phx-click="test_click">Test Click</button>
      </div>

      <div style="margin: 12px 0;">
        <strong>Current Devices:</strong> <%= @device_count %>
      </div>

      <div>
        <strong>Status</strong>
        <pre style="background:#f7f7f7; padding:8px; border:1px solid #ddd; max-height:280px; overflow:auto;">{inspect(@device_status)}</pre>
      </div>
    </div>
    """
  end
end
