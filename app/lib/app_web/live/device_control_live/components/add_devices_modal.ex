defmodule AppWeb.DeviceControlLive.AddDevicesModal do
  use Phoenix.Component

  def render(assigns) do
    ~H"""
    <%= if @show_add_devices_modal do %>
      <div class="fixed inset-0 bg-black/60 flex items-center justify-center z-50" phx-click="close_add_devices_modal">
        <div class="bg-gray-800 rounded-lg p-6 w-full max-w-md shadow-xl border border-gray-600" phx-click="stop_propagation">
          <h3 class="text-xl font-bold text-white text-center mb-6">Add Devices</h3>

          <form phx-submit="add_devices">
            <%= for model <- @device_models do %>
              <div class="mb-4 p-4 bg-gray-700 border border-gray-600 rounded-lg">
                <div class="flex justify-between items-center">
                  <div>
                    <strong class="text-white"><%= model.name %></strong>
                    <div class="text-sm text-gray-300 mt-1">
                      <%= model.description %>
                    </div>
                  </div>
                  <div class="flex items-center">
                    <label class="text-white text-sm mr-2">Add:</label>
                    <input
                      name={"add_#{model.id}"}
                      type="number"
                      min="0"
                      value="0"
                      class="bg-gray-600 text-white border border-gray-500 rounded px-2 py-1 w-16 text-center focus:outline-none focus:ring-2 focus:ring-blue-500"
                    />
                  </div>
                </div>
              </div>
            <% end %>

            <div class="flex justify-end gap-3 mt-6">
              <button
                type="button"
                phx-click="close_add_devices_modal"
                class="bg-gray-600 hover:bg-gray-500 text-white font-medium py-2 px-4 rounded-md transition-colors"
              >
                Cancel
              </button>
              <button
                type="submit"
                class="bg-blue-600 hover:bg-blue-700 text-white font-medium py-2 px-4 rounded-md transition-colors"
              >
                Add Devices
              </button>
            </div>
          </form>
        </div>
      </div>
    <% end %>
    """
  end
end
