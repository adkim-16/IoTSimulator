defmodule AppWeb.SimulationManagementLive.SimulationList do
  use Phoenix.Component
  alias AppBackend.Simulations.Simulation

  def render(assigns) do
    ~H"""
    <h2 class="text-xl font-semibold mb-4">Simulations:</h2>

    <%= if Enum.empty?(@simulations) do %>
      <p class="text-gray-400">No simulations created yet.</p>
    <% else %>
      <div class="space-y-4">
        <%= for simulation <- @simulations do %>
          <.simulation_card
            simulation={simulation}
            starting_simulation_id={@starting_simulation_id}
            stopping_simulation_id={@stopping_simulation_id}
            running={@simulation_running_fn.(simulation)}
          />
        <% end %>
      </div>
    <% end %>
    """
  end

  defp simulation_card(assigns) do
    ~H"""
    <% is_starting = @starting_simulation_id == @simulation.id %>
    <% is_stopping = @stopping_simulation_id == @simulation.id %>

    <div class="relative bg-gray-700 rounded-lg p-4 flex justify-between items-center shadow-lg overflow-hidden transition">
      <div class={
        "absolute left-0 top-0 h-full w-[8px] " <>
          cond do
            is_starting or is_stopping -> "bg-yellow-500 rounded-l-lg"
            @running -> "bg-green-500 rounded-l-lg"
            true -> "bg-red-500 rounded-l-lg"
          end
      }>
      </div>

      <div class="ml-3">
        <h3 class="text-lg font-semibold"><%= @simulation.name %></h3>
        <p class="text-gray-300 text-sm mt-1 flex items-center gap-2">
          <span>
            Status:
            <span class={
              cond do
                is_starting or is_stopping -> "text-yellow-400"
                @running -> "text-green-400"
                true -> "text-red-400"
              end
            }>
              <%= cond do
                is_starting -> "Starting..."
                is_stopping -> "Stopping..."
                @running -> "Running"
                true -> "Stopped"
              end %>
            </span>
          </span>
          <span class="text-gray-400">|</span>
          <span class="flex items-center gap-1">
            <svg width="16.5" height="16" viewBox="0 0 33 32" fill="none" xmlns="http://www.w3.org/2000/svg">
              <path fill-rule="evenodd" clip-rule="evenodd" d="M10.7914 2.45723C10.4875 3.193 10.4875 4.12271 10.4875 5.99613C10.4875 7.86954 10.4875 8.79525 10.7914 9.53502C11.1973 10.5147 11.9751 11.2925 12.9509 11.6943C13.6867 11.9983 14.6165 11.9983 16.49 11.9983V15.997H7.49225C6.6968 15.997 5.93393 16.313 5.37146 16.8754C4.80899 17.4378 4.493 18.2007 4.493 18.9961V20.0217C3.83917 20.0557 3.37128 20.1297 2.96338 20.2997C1.98363 20.7055 1.20582 21.4833 0.803924 22.459C0.5 23.1947 0.5 24.1265 0.5 25.9979C0.5 27.8693 0.5 28.797 0.803924 29.5368C1.20982 30.5165 1.98763 31.2942 2.96338 31.6961C3.6992 32 4.62897 32 6.5025 32C8.37603 32 9.3018 32 10.0416 31.6961C11.0214 31.2902 11.7992 30.5125 12.2011 29.5368C12.505 28.801 12.505 27.8693 12.505 25.9979C12.505 24.1265 12.505 23.1987 12.2011 22.459C11.7953 21.4819 11.0188 20.7054 10.0416 20.2997C9.3058 19.9958 8.37603 19.9957 6.5025 19.9957V18.9961C6.5025 18.7309 6.60783 18.4767 6.79532 18.2892C6.98281 18.1017 7.2371 17.9964 7.50225 17.9964H25.4978C25.7629 17.9964 26.0172 18.1017 26.2047 18.2892C26.3922 18.4767 26.4975 18.7309 26.4975 18.9961V19.9957C24.634 19.9957 23.6982 19.9958 22.9584 20.2997C21.9786 20.7055 21.2008 21.4833 20.7989 22.459C20.495 23.1947 20.495 24.1265 20.495 25.9979C20.495 27.8693 20.495 28.797 20.7989 29.5368C21.2048 30.5165 21.9826 31.2942 22.9584 31.6961C23.6942 32 24.626 32 26.4975 32C28.369 32 29.2968 32 30.0366 31.6961C31.0164 31.2902 31.7942 30.5125 32.1961 29.5368C32.5 28.801 32.5 27.8693 32.5 25.9979C32.5 24.1265 32.5 23.1987 32.1961 22.459C31.7903 21.4819 31.0138 20.7054 30.0366 20.2997C29.6287 20.1317 29.1608 20.0557 28.507 20.0217V18.9961C28.507 18.2007 28.191 17.4378 27.6285 16.8754C27.0661 16.313 26.3032 15.997 25.5077 15.997H18.5095V11.9783C19.1633 11.9443 19.6312 11.8703 20.0391 11.7003C21.0189 11.2945 21.7967 10.5167 22.1986 9.54102C22.5025 8.80525 22.5025 7.87554 22.5025 6.00212C22.5025 4.12871 22.5025 3.203 22.1986 2.46323C21.7928 1.48614 21.0163 0.709678 20.0391 0.303905C19.3033 0 18.3735 0 16.5 0C14.6265 0 13.7007 0 12.9609 0.303905C11.9811 0.709778 11.2033 1.48753 10.8014 2.46323L10.7914 2.45723ZM2.71345 23.0508C2.4955 23.4787 2.4955 24.0385 2.4955 25.1501V26.7496C2.4955 27.8693 2.4955 28.4291 2.71345 28.849C2.9054 29.2249 3.21132 29.5308 3.58723 29.7227C4.01512 29.9406 4.57498 29.9406 5.6867 29.9406H7.2863C8.40602 29.9406 8.96588 29.9406 9.38578 29.7227C9.76169 29.5308 10.0676 29.2249 10.2596 28.849C10.4775 28.4211 10.4775 27.8613 10.4775 26.7496V25.1501C10.4775 24.0305 10.4775 23.4707 10.2596 23.0508C10.0679 22.6746 9.76199 22.3688 9.38578 22.1771C8.95789 21.9591 8.39803 21.9591 7.2863 21.9591H5.6867C4.56698 21.9591 4.00712 21.9591 3.58723 22.1771C3.21101 22.3688 2.90514 22.6746 2.71345 23.0508ZM22.4885 25.1501C22.4885 24.0305 22.4885 23.4707 22.7064 23.0508C22.8984 22.6749 23.2043 22.369 23.5802 22.1771C24.0081 21.9591 24.568 21.9591 25.6797 21.9591H27.2793C28.399 21.9591 28.9589 21.9591 29.3788 22.1771C29.7547 22.369 30.0606 22.6749 30.2526 23.0508C30.4705 23.4787 30.4705 24.0385 30.4705 25.1501V26.7496C30.4705 27.8693 30.4705 28.4291 30.2526 28.849C30.0609 29.2252 29.755 29.531 29.3788 29.7227C28.9509 29.9406 28.391 29.9406 27.2793 29.9406H25.6797C24.56 29.9406 24.0001 29.9406 23.5802 29.7227C23.204 29.531 22.8981 29.2252 22.7064 28.849C22.4885 28.4211 22.4885 27.8613 22.4885 26.7496V25.1501ZM12.7109 2.95708C12.493 3.38494 12.493 3.94477 12.493 5.05642V6.65592C12.493 7.77557 12.493 8.33539 12.7109 8.75526C12.9029 9.13115 13.2088 9.43705 13.5847 9.62899C14.0126 9.84692 14.5725 9.84692 15.6842 9.84692H17.2838C18.4035 9.84692 18.9634 9.84692 19.3833 9.62899C19.7592 9.43705 20.0651 9.13115 20.2571 8.75526C20.475 8.3274 20.475 7.76757 20.475 6.65592V5.05642C20.475 3.93677 20.475 3.37694 20.2571 2.95708C20.0654 2.58089 19.7595 2.27503 19.3833 2.08335C18.9554 1.86542 18.3955 1.86542 17.2838 1.86542H15.6842C14.5645 1.86542 14.0046 1.86542 13.5847 2.08335C13.2085 2.27503 12.9026 2.58089 12.7109 2.95708Z" fill="#E5E5E5"/>
            </svg>
            <%= Simulation.device_count(@simulation) %>
          </span>
          <span class="text-gray-400">|</span>
          <span>Created: <%= Calendar.strftime(@simulation.updated_at, "%Y-%m-%d %H:%M") %></span>
        </p>
      </div>

      <div class="flex gap-2 z-10">
        <%= if @running do %>
          <a
            href={"/simulations/#{@simulation.id}/devices"}
            class="bg-blue-600 hover:bg-blue-500 text-white px-3 py-1 rounded text-sm"
          >
            View Live
          </a>
          <button
            phx-click="stop_simulation"
            phx-value-id={@simulation.id}
            disabled={is_stopping or is_starting}
            class={"px-3 py-1 rounded text-sm text-white " <>
              if(is_stopping, do: "bg-yellow-500 cursor-not-allowed", else: "bg-red-600 hover:bg-red-500")}
          >
            <%= if is_stopping, do: "Stopping...", else: "Stop" %>
          </button>
        <% else %>
          <button
            phx-click="start_simulation"
            phx-value-id={@simulation.id}
            disabled={is_stopping or is_starting}
            class={"px-3 py-1 rounded text-sm text-white " <>
              if(is_starting, do: "bg-yellow-500 cursor-not-allowed", else: "bg-green-600 hover:bg-green-500")}
          >
            <%= if is_starting, do: "Starting...", else: "Start" %>
          </button>
        <% end %>

        <button
          phx-click="delete_simulation"
          phx-value-id={@simulation.id}
          class="bg-gray-500 hover:bg-gray-400 text-white px-3 py-1 rounded text-sm"
        >
          Delete
        </button>
      </div>
    </div>
    """
  end
end
