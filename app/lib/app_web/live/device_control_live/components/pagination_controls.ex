defmodule AppWeb.DeviceControlLive.PaginationControls do
  use Phoenix.Component

  def render(assigns) do
    ~H"""
    <div class="flex justify-between items-center my-6">
      <button
        phx-click="prev_page"
        disabled={@current_page == 1}
        class="flex items-center gap-2 px-4 py-2 text-sm font-medium text-white border border-gray-600 rounded-lg hover:bg-gray-600 hover:border-gray-500 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 focus:ring-offset-gray-800 disabled:bg-transparent disabled:text-gray-500 disabled:border-gray-700 disabled:cursor-not-allowed transition-all duration-200"
      >
        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 19l-7-7 7-7"/>
        </svg>
        Previous
      </button>

      <div class="flex items-center gap-6">
        <span class="text-sm font-medium text-gray-300">
          Page <%= @current_page %> of <%= @total_pages %>
          (Showing {(@current_page - 1) * @page_size + 1}-{min(@current_page * @page_size, @total_devices)} of {@total_devices})
        </span>
      </div>

      <button
        phx-click="next_page"
        disabled={@current_page == @total_pages}
        class="flex items-center gap-2 px-4 py-2 text-sm font-medium text-white border border-gray-600 rounded-lg hover:bg-gray-600 hover:border-gray-500 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 focus:ring-offset-gray-800 disabled:bg-transparent disabled:text-gray-500 disabled:border-gray-700 disabled:cursor-not-allowed transition-all duration-200"
      >
        Next
        <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7"/>
        </svg>
      </button>
    </div>
    """
  end
end
