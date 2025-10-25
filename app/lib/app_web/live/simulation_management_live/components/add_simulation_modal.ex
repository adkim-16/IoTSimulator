defmodule AppWeb.SimulationManagementLive.AddSimulationModal do
  use Phoenix.Component

  def render(assigns) do
    ~H"""
    <%= if @show_add_modal do %>
      <div class="fixed inset-0 bg-black/60 flex items-center justify-center z-50">
        <div class="bg-gray-800 rounded-lg p-6 w-full max-w-md shadow-xl">
          <h3 class="text-xl font-semibold mb-4">Add Simulation</h3>
          <form phx-submit="create_simulation" class="space-y-4">
            <div>
              <label class="block text-sm font-medium mb-1">Simulation Name</label>
              <input
                name="name"
                type="text"
                required
                class="w-full bg-gray-700 border border-gray-600 rounded px-3 py-2 text-white focus:outline-none focus:ring focus:ring-blue-500"
              />
            </div>

            <div>
              <label class="block text-sm font-medium mb-3">Device Configuration:</label>
              <div class="space-y-3">
                <%= for model <- @device_models do %>
                  <div class="bg-gray-700 rounded-lg p-3">
                    <div class="flex justify-between items-center">
                      <div>
                        <strong class="text-white"><%= model.name %></strong>
                        <div class="text-sm text-gray-300 mt-1">
                          <%= model.description %>
                        </div>
                      </div>
                      <div class="flex items-center">
                        <label class="text-sm mr-2">Quantity:</label>
                        <input
                          name={"model_#{model.id}"}
                          type="number"
                          min="0"
                          value="0"
                          class="w-16 bg-gray-600 border border-gray-500 rounded px-2 py-1 text-white text-center focus:outline-none focus:ring focus:ring-blue-500"
                        />
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>

            <div class="flex justify-end gap-3 pt-4">
              <button
                type="button"
                phx-click="close_add_modal"
                class="bg-gray-600 hover:bg-gray-500 text-white px-4 py-2 rounded"
              >
                Cancel
              </button>
              <button
                type="submit"
                class="bg-blue-600 hover:bg-blue-500 text-white px-4 py-2 rounded"
              >
                Create
              </button>
            </div>
          </form>
        </div>
      </div>
    <% end %>
    """
  end
end
