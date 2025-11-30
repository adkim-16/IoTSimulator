defmodule AppWeb.DeviceControlLive.ControlModal do
  use AppWeb, :html

  def render(assigns) do
    ~H"""
    <%= if @show_control_modal do %>
      <div class="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50" phx-click="close_control_modal">
        <div class="bg-gray-800 rounded-lg shadow-2xl max-w-2xl w-full mx-4 border border-gray-600" phx-click="stop_propagation">
          <div class="p-6 border-b border-gray-600">
            <div class="flex items-center justify-between">
              <h3 class="text-xl font-bold text-white">Send Control Message</h3>
              <button phx-click="close_control_modal" class="text-gray-400 hover:text-white">
                <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                  <line x1="18" y1="6" x2="6" y2="18"></line>
                  <line x1="6" y1="6" x2="18" y2="18"></line>
                </svg>
              </button>
            </div>
          </div>

          <form phx-submit="send_control_message" class="p-6 space-y-4">
            <div>
              <label class="block text-sm font-medium text-gray-300 mb-2">
                Command <span class="text-red-400">*</span>
              </label>
              <input
                type="text"
                name="command"
                value={@control_command}
                placeholder="e.g., turn_on, set_temp, restart"
                required
                class="w-full px-4 py-2 bg-gray-700 text-white border border-gray-600 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
              />
              <p class="mt-1 text-sm text-gray-400">Enter the command to send to selected devices</p>
            </div>

            <div>
              <label class="block text-sm font-medium text-gray-300 mb-2">
                Value (Optional)
              </label>
              <input
                type="text"
                name="value"
                value={@control_value}
                placeholder="e.g., 72, on, high"
                class="w-full px-4 py-2 bg-gray-700 text-white border border-gray-600 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
              />
              <p class="mt-1 text-sm text-gray-400">Optional value parameter for the command</p>
            </div>

            <div class="bg-blue-900/30 border border-blue-500/50 rounded-md p-4">
              <p class="text-sm text-blue-200">
                <strong>Note:</strong> Control message will be sent to all selected devices.
                Each device will acknowledge when the message is received.
              </p>
            </div>

            <div class="flex gap-3 pt-4">
              <button
                type="submit"
                class="flex-1 bg-blue-600 hover:bg-blue-700 text-white font-medium py-2 px-4 rounded-md transition-colors"
              >
                Send Message
              </button>
              <button
                type="button"
                phx-click="close_control_modal"
                class="flex-1 bg-gray-600 hover:bg-gray-700 text-white font-medium py-2 px-4 rounded-md transition-colors"
              >
                Cancel
              </button>
            </div>
          </form>
        </div>
      </div>
    <% end %>
    """
  end
end
