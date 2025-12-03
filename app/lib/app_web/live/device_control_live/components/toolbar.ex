defmodule AppWeb.DeviceControlLive.Toolbar do
  use AppWeb, :html

  def render(assigns) do
    ~H"""
    <div class="space-y-6 mb-8">
      <div class="flex flex-wrap items-center justify-between gap-3 text-white mt-4">
        <div class="flex items-center gap-2">
          <svg width="50" height="50" viewBox="0 0 70 70" fill="none" xmlns="http://www.w3.org/2000/svg">
            <path d="M16.2497 46.2499C20.3919 46.2499 23.7498 49.6079 23.7498 53.75C23.7498 57.8856 20.4024 61.2395 16.2691 61.2499H16.2304C12.1101 61.2395 8.77078 57.9065 8.75 53.7887V53.7111C8.77092 49.5868 12.1207 46.2499 16.2497 46.2499ZM16.25 27.5002C30.7475 27.5002 42.5 39.2526 42.5 53.7502C42.5 56.3562 42.1202 58.8736 41.4129 61.2499H33.44C34.4434 58.9531 35 56.4166 35 53.7502C35 43.3948 26.6053 35.0001 16.25 35.0001C13.5834 35.0001 11.0467 35.5569 8.75 36.5604V28.5872C11.1264 27.88 13.6438 27.5002 16.25 27.5002ZM16.2496 8.75C41.1024 8.75 61.2497 28.8972 61.2497 53.75C61.2497 56.3053 61.0366 58.8108 60.6274 61.2499H52.9994C53.4997 58.7813 53.751 56.2688 53.7497 53.75C53.7496 33.0393 36.9603 16.25 16.2496 16.25C13.6813 16.25 11.1732 16.5082 8.75 17.0002V9.37221C11.2283 8.95721 13.7368 8.74909 16.2496 8.75Z" fill="white" />
          </svg>
          <span class="text-3xl font-bold">LIVE VIEW</span>
          <span class="text-3xl font-bold">:</span>

          <form phx-change="navigate_simulation" class="flex">
            <select
              name="simulation_id"
              class="bg-gray-800 border border-gray-600 text-white text-xl font-semibold rounded-md px-3 py-2 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500 min-w-[220px]"
            >
              <option value="">Select simulation…</option>
              <%= for simulation <- @running_simulations do %>
                <option value={simulation.id} selected={simulation.id == to_string(@current_simulation_id)}>
                  <%= simulation.name %>
                </option>
              <% end %>
            </select>
          </form>
        </div>

        <div class="flex items-center gap-3">
          <.link
            navigate={if @current_simulation_id, do: ~p"/performance?sim=#{@current_simulation_id}", else: ~p"/performance"}
            class="bg-yellow-400 hover:bg-yellow-300 text-gray-900 font-semibold px-4 py-2 rounded-md shadow inline-flex items-center gap-2"
          >
            View Performance
          </.link>

          <button
            phx-click="save_simulation"
            class="bg-green-600 hover:bg-green-700 text-white px-4 py-2 rounded-md transition-colors flex items-center gap-2"
          >
            Save Simulation
          </button>
        </div>
      </div>

      <%= if @message do %>
        <div class="flex items-center justify-between gap-4 rounded border border-blue-500 bg-blue-800/40 p-3">
          <div class="text-blue-200"><%= @message %></div>
          <button phx-click="clear_message" class="text-sm underline hover:text-blue-300">Clear</button>
        </div>
      <% end %>

      <div class="mb-4 flex flex-wrap gap-6">
        <div class="text-white text-lg font-medium">
          Number of Devices: <span class="text-blue-400 font-bold"><%= @device_count %></span>
        </div>
        <div class="text-white text-lg font-medium">
          CPU Utilization: <span class="text-green-400 font-bold">
            <%= if @cpu_utilization do %>
              <%= Float.round(@cpu_utilization, 1) %>%
            <% else %>
              0.0%
            <% end %>
          </span>
        </div>
        <div class="text-white text-lg font-medium">
          RAM Utilization: <span class="text-emerald-400 font-bold">
            <%= if @ram_utilization do %>
              <%= Float.round(@ram_utilization, 1) %>%
            <% else %>
              0.0%
            <% end %>
          </span>
        </div>
        <div class="text-white text-lg font-medium">
          Latency: <span class="text-purple-400 font-bold">
            <%= if @latency_ms do %>
              <%= Float.round(@latency_ms, 1) %>ms
            <% else %>
              0.0ms
            <% end %>
          </span>
        </div>
        <div class="text-white text-lg font-medium">
          Messages/sec: <span class="text-orange-400 font-bold">
            <%= if @messages_per_second do %>
              <%= Float.round(@messages_per_second, 1) %>
            <% else %>
              0.0
            <% end %>
          </span>
        </div>
      </div>
    </div>

    <div class="flex justify-between items-center mb-4">
      <div class="flex items-center gap-4">
        <h2 class="text-white font-semibold">Devices:</h2>

        <form phx-submit="search_change" class="relative">
          <input
            type="text"
            placeholder="Search devices..."
            value={@search_term}
            name="search_term"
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
        </form>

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
          Showing <strong><%= @total_devices %></strong> of <strong><%= @device_count %></strong> devices
        </div>
      </div>

      <div class="flex items-center gap-3">
        <div class="relative inline-block" phx-click="stop_propagation">
          <button
            phx-click="toggle_actions_dropdown"
            class="bg-blue-600 hover:bg-blue-700 text-white px-4 py-2 rounded-md transition-colors flex items-center gap-2 shadow-md"
          >
            <span>Actions</span>
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <polyline points="6 9 12 15 18 9"></polyline>
            </svg>
          </button>

          <%= if @show_actions_dropdown do %>
            <div class="absolute right-0 mt-2 bg-gray-800 shadow-2xl z-50 rounded-lg border border-gray-600 min-w- overflow-hidden">
              <div class="absolute -top-2 right-4 w-4 h-4 bg-gray-800 border-l border-t border-gray-600 transform rotate-45"></div>

              <div class="py-1">
                <button
                  phx-click="show_add_devices_modal"
                  class="w-full px-4 py-3 text-left text-white hover:bg-gray-700 transition-colors flex items-center gap-3 group whitespace-nowrap"
                >
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" class="group-hover:text-blue-400 transition-colors">
                    <circle cx="12" cy="12" r="10"></circle>
                    <line x1="12" y1="8" x2="12" y2="16"></line>
                    <line x1="8" y1="12" x2="16" y2="12"></line>
                  </svg>
                  <span>Add Devices</span>
                </button>

                <div class="border-t border-gray-600 my-1"></div>

                <button
                  phx-click="select_all"
                  class="w-full px-4 py-3 text-left text-white hover:bg-gray-700 transition-colors flex items-center gap-3 group whitespace-nowrap"
                >
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" class="group-hover:text-blue-400 transition-colors">
                    <polyline points="9 11 12 14 22 4"></polyline>
                    <path d="M21 12v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11"></path>
                  </svg>
                  <span>Select All</span>
                </button>

                <div class="border-t border-gray-600 my-1"></div>

                <button
                  phx-click="deselect_all"
                  class="w-full px-4 py-3 text-left text-white hover:bg-gray-700 transition-colors flex items-center gap-3 group whitespace-nowrap"
                >
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" class="group-hover:text-blue-400 transition-colors">
                    <rect x="3" y="3" width="18" height="18" rx="2" ry="2"></rect>
                  </svg>
                  <span>Deselect All</span>
                </button>

                <div class="border-t border-gray-600 my-1"></div>

                <button
                  phx-click="toggle_on"
                  class="w-full px-4 py-3 text-left text-white hover:bg-gray-700 transition-colors flex items-center gap-3 group whitespace-nowrap"
                >
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" class="group-hover:text-blue-400 transition-colors">
                    <circle cx="12" cy="12" r="9" />
                  </svg>
                  <span>Toggle On</span>
                </button>

                <div class="border-t border-gray-600 my-1"></div>

                <button
                  phx-click="toggle_off"
                  class="w-full px-4 py-3 text-left text-white hover:bg-gray-700 transition-colors flex items-center gap-3 group whitespace-nowrap"
                >
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" class="group-hover:text-blue-400 transition-colors">
                    <line x1="6" y1="6" x2="18" y2="18" />
                    <line x1="18" y1="6" x2="6" y2="18" />
                  </svg>
                  <span>Toggle Off</span>
                </button>

                <div class="border-t border-gray-600 my-1"></div>

                <button
                  phx-click="show_frequency_modal"
                  class="w-full px-4 py-3 text-left text-white hover:bg-gray-700 transition-colors flex items-center gap-3 group whitespace-nowrap"
                >
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" class="group-hover:text-blue-400 transition-colors">
                    <path d="M12 15.5a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7Zm7.94-4.06a1 1 0 0 0 0-1.38l-1.42-1.42.3-2a1 1 0 0 0-.78-1.13l-2-.3-1.42-1.42a1 1 0 0 0-1.38 0L12 4.06l-1.24-.85a1 1 0 0 0-1.38 0L8 4.63l-2 .3a1 1 0 0 0-.78 1.13l.3 2-1.42 1.42a1 1 0 0 0 0 1.38L5.5 12l-.85 1.24a1 1 0 0 0 0 1.38l1.42 1.42-.3 2a1 1 0 0 0 .78 1.13l2 .3 1.42 1.42a1 1 0 0 0 1.38 0L12 19.94l1.24.85a1 1 0 0 0 1.38 0l1.42-1.42 2-.3a1 1 0 0 0 .78-1.13l-.3-2 1.42-1.42a1 1 0 0 0 0-1.38L19.5 12l.85-1.24Z"/>
                  </svg>
                  <span>Configure Frequency</span>
                </button>

                <div class="border-t border-gray-600 my-1"></div>

                <button
                  phx-click="reset_devices"
                  class="w-full px-4 py-3 text-left text-white hover:bg-gray-700 transition-colors flex items-center gap-3 group whitespace-nowrap"
                >
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" class="group-hover:text-blue-400 transition-colors">
                    <path d="M3 12a9 9 0 0 1 9-9 9.75 9.75 0 0 1 6.74 2.74L21 8"></path>
                    <path d="M21 3v5h-5"></path>
                    <path d="M21 12a9 9 0 0 1-9 9 9.75 9.75 0 0 1-6.74-2.74L3 16"></path>
                    <path d="M3 21v-5h5"></path>
                  </svg>
                  <span>Reset</span>
                </button>

                <div class="border-t border-gray-600 my-1"></div>

                <%!-- <button
                  phx-click="show_control_modal"
                  class="w-full px-4 py-3 text-left text-white hover:bg-gray-700 transition-colors flex items-center gap-3 group whitespace-nowrap"
                >
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" class="group-hover:text-blue-400 transition-colors">
                    <path d="M22 2 11 13"></path>
                    <path d="M22 2 15 22 11 13 2 9 22 2Z"></path>
                  </svg>
                  <span>Send Control Message</span>
                </button>

                <div class="border-t border-gray-600 my-1"></div> --%>

                <button
                  phx-click="remove_selected_devices"
                  class="w-full px-4 py-3 text-left text-red-400 hover:bg-red-900/20 hover:text-red-300 transition-colors flex items-center gap-3 group whitespace-nowrap"
                >
                  <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" class="group-hover:text-red-300 transition-colors">
                    <polyline points="3 6 5 6 21 6"></polyline>
                    <path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"></path>
                  </svg>
                  <span>Remove Selected</span>
                </button>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end
end
