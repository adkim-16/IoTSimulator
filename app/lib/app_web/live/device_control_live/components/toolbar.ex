defmodule AppWeb.DeviceControlLive.Toolbar do
  use Phoenix.Component

  def render(assigns) do
    ~H"""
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
    """
  end
end
