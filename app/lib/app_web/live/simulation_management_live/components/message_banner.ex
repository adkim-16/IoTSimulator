defmodule AppWeb.SimulationManagementLive.MessageBanner do
  use Phoenix.Component
  import Phoenix.HTML

  def render(assigns) do
    ~H"""
    <%= if @message do %>
      <div class="mb-6 bg-blue-800/40 border border-blue-500 text-blue-200 p-3 rounded flex justify-between items-center">
        <span><%= raw(@message) %></span>
        <button phx-click="clear_message" class="text-sm underline hover:text-blue-300">
          Clear
        </button>
      </div>
    <% end %>
    """
  end
end
