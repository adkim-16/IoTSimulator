defmodule AppWeb.DeviceControlLive.FilterModal do
  use Phoenix.Component

  def render(assigns) do
    ~H"""
    <%= if @show_filters_modal do %>
      <div class="fixed inset-0 bg-black/60 flex items-center justify-center z-50" phx-click="close_filters_modal">
        <div class="bg-gray-800 rounded-lg p-6 w-full max-w-md shadow-xl border border-gray-600" phx-click="stop_propagation">
          <div class="flex justify-between items-center mb-6">
            <h3 class="text-xl font-bold text-white">Advanced Filtering</h3>
            <button phx-click="close_filters_modal" class="text-gray-400 hover:text-white transition-colors">
              <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                <line x1="18" y1="6" x2="6" y2="18"></line>
                <line x1="6" y1="6" x2="18" y2="18"></line>
              </svg>
            </button>
          </div>

          <form phx-submit="apply_filters">
            <div class="space-y-4">
              <div>
                <label class="block text-white text-sm font-medium mb-2">Search Term</label>
                <div class="flex gap-2">
                  <select
                    name="search_type"
                    class="bg-gray-700 text-white border border-gray-600 rounded-md px-3 py-2 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500"
                  >
                    <option value="contains" selected={@search_type == "contains"}>Contains</option>
                    <option value="starts_with" selected={@search_type == "starts_with"}>Starts With</option>
                    <option value="ends_with" selected={@search_type == "ends_with"}>Ends With</option>
                  </select>
                  <input
                    type="text"
                    name="search_term"
                    placeholder="Enter search term..."
                    value={@search_term}
                    class="bg-gray-700 text-white border border-gray-600 rounded-md px-3 py-2 text-sm flex-1 focus:outline-none focus:ring-2 focus:ring-blue-500"
                  />
                </div>
              </div>

              <div>
                <label class="block text-white text-sm font-medium mb-2">Status</label>
                <select
                  name="status_filter"
                  class="bg-gray-700 text-white border border-gray-600 rounded-md px-3 py-2 text-sm w-full focus:outline-none focus:ring-2 focus:ring-blue-500"
                >
                  <option value="all" selected={@status_filter == "all"}>All</option>
                  <option value="online" selected={@status_filter == "online"}>🌐 Online</option>
                  <option value="offline" selected={@status_filter == "offline"}>🔴 Offline</option>
                </select>
              </div>
            </div>

            <div class="mt-6 flex gap-3">
              <button type="button" phx-click="clear_filters" class="flex-1 bg-gray-600 hover:bg-gray-500 text-white font-medium py-2 px-4 rounded-md transition-colors">
                Clear Filters
              </button>
              <button type="submit" class="flex-1 bg-blue-600 hover:bg-blue-700 text-white font-medium py-2 px-4 rounded-md transition-colors">
                Apply Filters
              </button>
            </div>
          </form>
        </div>
      </div>
    <% end %>
    """
  end
end
