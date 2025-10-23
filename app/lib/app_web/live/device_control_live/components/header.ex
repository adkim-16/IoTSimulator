defmodule AppWeb.DeviceControlLive.Header do
  use Phoenix.Component

  def render(assigns) do
    ~H"""
    <div>
      <div class="flex justify-between items-center my-6">
        <h1 class="text-3xl font-bold flex items-center gap-2">
          <svg width="50" height="50" viewBox="0 0 70 70" fill="none" xmlns="http://www.w3.org/2000/svg">
            <path d="M16.2497 46.2499C20.3919 46.2499 23.7498 49.6079 23.7498 53.75C23.7498 57.8856 20.4024 61.2395 16.2691 61.2499H16.2304C12.1101 61.2395 8.77078 57.9065 8.75 53.7887V53.7111C8.77092 49.5868 12.1207 46.2499 16.2497 46.2499ZM16.25 27.5002C30.7475 27.5002 42.5 39.2526 42.5 53.7502C42.5 56.3562 42.1202 58.8736 41.4129 61.2499H33.44C34.4434 58.9531 35 56.4166 35 53.7502C35 43.3948 26.6053 35.0001 16.25 35.0001C13.5834 35.0001 11.0467 35.5569 8.75 36.5604V28.5872C11.1264 27.88 13.6438 27.5002 16.25 27.5002ZM16.2496 8.75C41.1024 8.75 61.2497 28.8972 61.2497 53.75C61.2497 56.3053 61.0366 58.8108 60.6274 61.2499H52.9994C53.4997 58.7813 53.751 56.2688 53.7497 53.75C53.7496 33.0393 36.9603 16.25 16.2496 16.25C13.6813 16.25 11.1732 16.5082 8.75 17.0002V9.37221C11.2283 8.95721 13.7368 8.74909 16.2496 8.75Z" fill="white"/>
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
    </div>
    """
  end
end
