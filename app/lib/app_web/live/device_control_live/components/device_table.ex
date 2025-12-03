defmodule AppWeb.DeviceControlLive.DeviceTable do
  use Phoenix.Component
  alias AppBackend.Devices.FrequencyFormatter

  def render(assigns) do
    ~H"""
    <div class="bg-gray-800 rounded-lg overflow-hidden">
      <table class="w-full border-collapse">
        <thead class="bg-gray-700">
          <tr>
            <%= for header <- @device_table_headers do %>
              <th class="px-4 py-3 text-left text-xs font-medium text-gray-300 uppercase tracking-wider border-r border-gray-600 last:border-r-0"><%= header %></th>
            <% end %>
          </tr>
        </thead>

        <tbody id="device-table-body" phx-update="replace" class="bg-gray-800 divide-y divide-gray-700">
          <%= for entry <- @device_value_list do %>
            <tr id={"device-#{entry["id"]}"} class="hover:bg-gray-700 transition-colors">
              <td class="px-4 py-3 text-sm text-white border-r border-gray-600"><%= entry["id"] %></td>
              <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600"><%= entry["location"] %></td>
              <td class="px-4 py-3 text-sm text-white border-r border-gray-600"><%= entry["status"] %></td>
              <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600"><%= entry["battery"] %></td>
              <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600">
                <%= format_frequency_display(entry["frequency"]) %>
              </td>
              <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600"><%= entry["type"] %></td>
              <td class="px-4 py-3 text-sm text-white border-r border-gray-600">
                <%= case {entry["value"], entry["unit"]} do %>
                  <% {value, _unit} when value in [nil, ""] -> %>
                    <span class="text-gray-400">—</span>
                  <% {value, unit} when unit in [nil, ""] -> %>
                    <%= value %>
                  <% {value, unit} -> %>
                    <%= value %> <%= unit %>
                <% end %>
              </td>
              <td class="px-4 py-3 text-sm text-gray-300 border-r border-gray-600"><%= entry["last_updated"] %></td>
              <td class="px-4 py-3 text-center">
                <input
                  type="checkbox"
                  phx-click="toggle_row"
                  phx-value-id={entry["id"]}
                  checked={entry["selected"]}
                  class="w-4 h-4 text-blue-600 bg-gray-700 border-gray-600 rounded focus:ring-blue-500 focus:ring-2"
                />
              </td>
            </tr>
          <% end %>
        </tbody>
      </table>
    </div>
    """
  end

  # Helper to format frequency for display
  # Handles both integer (seconds) and already-formatted string
  defp format_frequency_display(frequency) when is_integer(frequency) do
    FrequencyFormatter.format_frequency(frequency)
  end

  defp format_frequency_display(frequency) when is_binary(frequency) do
    # Already formatted, return as-is
    frequency
  end

  defp format_frequency_display(_) do
    "every 30s"
  end
end
