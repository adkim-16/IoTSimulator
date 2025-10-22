defmodule AppWeb.SimulationManagementLive do
  use AppWeb, :live_view

  alias AppBackend.Simulations
  alias AppBackend.Simulations.Simulation
  alias AppBackend.DockerManager

  @impl true
  def mount(_params, session, socket) do
    current_user = get_current_user(session)
    simulations = Simulations.list_simulations()

    if connected?(socket), do: Phoenix.PubSub.subscribe(AppBackend.PubSub, "simulations")

    # Define available device model types (from your existing models)
    device_models = [
      %{id: "hvac_fan_001", name: "HVAC Fan Controller", description: "Temperature control, fan speed control, humidity sensing"},
      %{id: "air_sensor_001", name: "Air Quality Sensor", description: "CO2 measurement, PM2.5 measurement, temperature measurement"}
    ]

    {:ok,
     assign(socket,
       current_user: current_user,
       simulations: simulations,
       device_models: device_models,
       model_quantities: %{},
       message: nil,
       starting_simulation_id: nil,
       stopping_simulation_id: nil,
       show_add_modal: false,
       # Filtering state
       search_term: "",
       sort_by: "name",
       sort_direction: "asc",
       show_filters_modal: false
     )}
  end

  defp get_current_user(session) do
    case session["user_id"] do
      nil -> nil
      user_id -> AppBackend.Accounts.get_user!(user_id)
    end
  end

  # -- Modal events --
  @impl true
  def handle_event("open_add_modal", _params, socket) do
    {:noreply, assign(socket, show_add_modal: true)}
  end

  @impl true
  def handle_event("close_add_modal", _params, socket) do
    {:noreply, assign(socket, show_add_modal: false)}
  end

  # -- CRUD + Simulation events --
  @impl true
  def handle_event("create_simulation", params, socket) do
    name = params["name"]

    # Extract model quantities from form params
    model_quantities =
      socket.assigns.device_models
      |> Enum.map(fn model ->
        quantity_str = params["model_#{model.id}"] || "0"
        case Integer.parse(quantity_str) do
          {quantity, ""} when quantity >= 0 -> {model.id, quantity}
          _ -> {model.id, 0}
        end
      end)
      |> Enum.into(%{})
      |> Enum.filter(fn {_key, value} -> value > 0 end)
      |> Enum.into(%{})

    # Validate that at least one device type has quantity > 0
    total_devices = Enum.sum(Map.values(model_quantities))

    if total_devices > 0 do
      case Simulations.create_simulation(%{
             name: name,
             model_quantities: model_quantities
           }) do
        {:ok, _simulation} ->
          simulations = Simulations.list_simulations()

            {:noreply,
             assign(socket,
               simulations: simulations,
               new_simulation: %{name: "", device_count: 0},
               message: "Simulation created successfully!",
               show_add_modal: false
             )}

        {:error, _changeset} ->
          {:noreply, assign(socket, message: "Failed to create simulation")}
      end
    else
      {:noreply, assign(socket, message: "Please specify at least one device type with quantity > 0")}
    end
  end

  @impl true
  def handle_event("start_simulation", %{"id" => simulation_id}, socket) do
    case Simulations.get_simulation(simulation_id) do
      nil ->
        {:noreply, assign(socket, message: "Simulation not found")}

      simulation ->
        socket = assign(socket, starting_simulation_id: simulation.id)
        send(self(), {:start_simulation, simulation})
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("stop_simulation", %{"id" => simulation_id}, socket) do
    case Simulations.get_simulation(simulation_id) do
      nil ->
        {:noreply, assign(socket, message: "Simulation not found")}

      simulation ->
        socket = assign(socket, stopping_simulation_id: simulation.id)
        send(self(), {:stop_simulation, simulation})
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("delete_simulation", %{"id" => simulation_id}, socket) do
    case Simulations.get_simulation(simulation_id) do
      nil ->
        {:noreply, assign(socket, message: "Simulation not found")}

      simulation ->
        DockerManager.stop_simulation_container(simulation.id)

        case Simulations.delete_simulation(simulation_id) do
          {:ok, _simulation} ->
            simulations = Simulations.list_simulations()

            {:noreply,
             assign(socket,
               simulations: simulations,
               message: "Simulation deleted!"
             )}

          {:error, _} ->
            {:noreply, assign(socket, message: "Failed to delete simulation")}
        end
    end
  end

  @impl true
  def handle_event("clear_message", _params, socket) do
    {:noreply, assign(socket, message: nil)}
  end

  @impl true
  def handle_info({{Tortoise, _client_id}, _ref, _result}, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_info({:simulation_updated, updated_simulation}, socket) do
    # Update the simulations list with the updated simulation
    updated_simulations =
      socket.assigns.simulations
      |> Enum.map(fn sim ->
        if sim.id == updated_simulation.id, do: updated_simulation, else: sim
      end)

    {:noreply, assign(socket, simulations: updated_simulations)}
  end

  @impl true
  def handle_event("logout", _params, socket) do
    {:noreply,
     socket
     |> put_flash(:info, "You have been logged out")
     |> redirect(to: "/login")}
  end

  defp simulation_running?(simulation) do
    DockerManager.simulation_running?(simulation.id)
  end

  # -- Simulation start/stop handling --
  @impl true
  def handle_info({:start_simulation, simulation}, socket) do
    case DockerManager.start_simulation_container(simulation.id) do
      {:ok, _container_name} ->
        device_count = Simulation.device_count(simulation)

        Tortoise.Connection.subscribe("app_backend_subscriber", [
          {AppBackend.MQTT.TopicManager.simulation_data_topic(simulation.id), 0},
          {AppBackend.MQTT.TopicManager.simulation_config_status_topic(simulation.id), 1}
        ])

        case AppBackend.MQTT.Publisher.set_device_count(simulation.id, device_count) do
          {:ok, _ref} ->
            {:noreply, assign(socket,
              message: "Simulation started and device count sent",
              starting_simulation_id: nil
            )}

          :ok ->  # Add this clause to handle :ok response
            {:noreply, assign(socket,
              message: "Simulation started and device count sent",
              starting_simulation_id: nil
            )}

          {:error, reason} ->
            {:noreply,
            assign(socket,
              message:
                "Started container but failed to set device count: #{inspect(reason)}",
              starting_simulation_id: nil
            )}
        end

      {:error, output} ->
        {:noreply,
        assign(socket,
          message: "Failed to start simulation container: #{output}",
          starting_simulation_id: nil
        )}
    end
  end

  @impl true
  def handle_info({:stop_simulation, simulation}, socket) do
    case DockerManager.stop_simulation_container(simulation.id) do
      :ok ->
        {:noreply, assign(socket, message: "Stopping simulation...")}

      {:error, output} ->
        {:noreply,
         assign(socket,
           message: "Failed to stop container: #{output}",
           stopping_simulation_id: nil
         )}
    end
  end

  @impl true
  def handle_info({:simulation_status_changed, simulation_id, _status}, socket) do
    updated_simulations =
      Enum.map(socket.assigns.simulations, fn sim ->
        if sim.id == simulation_id do
          AppBackend.Simulations.get_simulation(sim.id)
        else
          sim
        end
      end)

    is_starting = socket.assigns.starting_simulation_id == simulation_id
    is_stopping = socket.assigns.stopping_simulation_id == simulation_id

    {:noreply,
     assign(socket,
       simulations: updated_simulations,
       message: nil,
       starting_simulation_id:
         if(is_starting, do: nil, else: socket.assigns.starting_simulation_id),
       stopping_simulation_id:
         if(is_stopping, do: nil, else: socket.assigns.stopping_simulation_id)
     )}
  end

  # -- Tailwind Render Function --
  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen text-gray-100 p-6">
      <div class="flex justify-between items-center mb-8">
        <h1 class="text-3xl font-bold flex items-center gap-2">
          <svg width="50" height="50" viewBox="0 0 70 70" fill="none" xmlns="http://www.w3.org/2000/svg">
            <path fill-rule="evenodd" clip-rule="evenodd" d="M57.6864 12.3137C57.999 12.6264 58.4187 13.4038 58.2351 15.2392C58.0542 17.0468 57.3148 19.4347 55.9321 22.2809C55.7649 22.6247 55.5931 22.9661 55.4166 23.3052V29.0898C60.8612 20.6142 62.8045 13.307 59.7488 10.2513C56.6687 7.1713 49.2691 9.17027 40.7071 14.7146L43.5616 16.3626C45.0019 15.4794 46.394 14.712 47.7194 14.0681C50.5654 12.6853 52.9534 11.9459 54.7609 11.7651C56.5964 11.5814 57.3739 12.0012 57.6864 12.3137ZM55.4166 46.6949V40.9103C60.8612 49.386 62.8045 56.6932 59.7488 59.7488C56.6677 62.8299 49.264 60.8285 40.6983 55.2799L43.5526 53.632C44.9962 54.5176 46.3913 55.2869 47.7194 55.932C50.5654 57.3148 52.9534 58.0542 54.7611 58.2351C56.5964 58.4187 57.3739 57.999 57.6864 57.6864C57.9991 57.3737 58.4188 56.5964 58.2351 54.7609C58.0543 52.9534 57.315 50.5654 55.9321 47.7192C55.7649 47.3754 55.5931 47.034 55.4166 46.6949ZM26.4476 53.632L29.3017 55.2799C20.7361 60.8285 13.3324 62.8299 10.2513 59.7488C7.19565 56.6932 9.13897 49.3862 14.5834 40.9106V46.6952C14.407 47.0342 14.2352 47.3756 14.0681 47.7192C12.6853 50.5654 11.9459 52.9534 11.7651 54.7609C11.5814 56.5964 12.0012 57.3737 12.3137 57.6864C12.6264 57.999 13.4038 58.4187 15.2392 58.2351C17.0468 58.0542 19.4347 57.3148 22.2809 55.932C23.6089 55.2869 25.0039 54.5176 26.4476 53.632ZM10.2513 10.2513C7.19565 13.307 9.13897 20.6139 14.5834 29.0895V23.3048C14.407 22.9659 14.2352 22.6245 14.0681 22.2809C12.6853 19.4347 11.9459 17.0468 11.7651 15.2392C11.5814 13.4038 12.0012 12.6264 12.3137 12.3137C12.6264 12.0012 13.4038 11.5814 15.2392 11.7651C17.0468 11.9459 19.4347 12.6852 22.2809 14.0681C23.6061 14.7119 24.9981 15.4793 26.4385 16.3625L29.293 14.7145C20.7311 9.17027 13.3314 7.1713 10.2513 10.2513ZM35 14.7875L52.5 24.8911V45.0983L35 55.202L17.5 45.0983V24.891L35 14.7875ZM46.6666 31.6219V41.7305L37.9166 46.7823V36.6737L46.6666 31.6219ZM32.0834 36.6737V46.7823L23.3334 41.7305V31.6219L32.0834 36.6737ZM35 31.6218L26.2542 26.5724L35 21.5231L43.7458 26.5724L35 31.6218Z" fill="white"/>
          </svg>
          SIMULATION MANAGEMENT
        </h1>

        <button phx-click="open_add_modal"
                class="bg-gray-600 hover:bg-gray-500 text-white font-medium px-4 py-2 rounded shadow">
          Add Simulation
        </button>
      </div>

      <%= if @message do %>
        <div class="mb-6 bg-blue-800/40 border border-blue-500 text-blue-200 p-3 rounded flex justify-between items-center">
          <span><%= raw(@message) %></span>
          <button phx-click="clear_message" class="text-sm underline hover:text-blue-300">Clear</button>
        </div>
      <% end %>

      <h2 class="text-xl font-semibold mb-4">Simulations:</h2>

      <%= if Enum.empty?(@simulations) do %>
        <p class="text-gray-400">No simulations created yet.</p>
      <% else %>
        <div class="space-y-4">
          <%= for simulation <- @simulations do %>
            <% running = simulation_running?(simulation) %>
            <% is_starting = @starting_simulation_id == simulation.id %>
            <% is_stopping = @stopping_simulation_id == simulation.id %>

            <div class="relative bg-gray-700 rounded-lg p-4 flex justify-between items-center shadow-lg overflow-hidden transition">
              <div class={
                "absolute left-0 top-0 h-full w-[8px] " <>
                  cond do
                    is_starting or is_stopping -> "bg-yellow-500 rounded-l-lg"
                    running -> "bg-green-500 rounded-l-lg"
                    true -> "bg-red-500 rounded-l-lg"
                  end
              }>
              </div>

              <div class="ml-3">
                <h3 class="text-lg font-semibold"><%= simulation.name %></h3>
                <p class="text-gray-300 text-sm mt-1 flex items-center gap-2">
                  <span>Status:
                    <span class={
                      cond do
                        is_starting or is_stopping -> "text-yellow-400"
                        running -> "text-green-400"
                        true -> "text-red-400"
                      end
                    }>
                      <%= cond do
                        is_starting -> "Starting..."
                        is_stopping -> "Stopping..."
                        running -> "Running"
                        true -> "Stopped"
                      end %>
                    </span>
                  </span>
                  <span class="text-gray-400">|</span>
                  <span class="flex items-center gap-1">
                    <svg width="16.5" height="16" viewBox="0 0 33 32" fill="none" xmlns="http://www.w3.org/2000/svg">
                      <path fill-rule="evenodd" clip-rule="evenodd" d="M10.7914 2.45723C10.4875 3.193 10.4875 4.12271 10.4875 5.99613C10.4875 7.86954 10.4875 8.79525 10.7914 9.53502C11.1973 10.5147 11.9751 11.2925 12.9509 11.6943C13.6867 11.9983 14.6165 11.9983 16.49 11.9983V15.997H7.49225C6.6968 15.997 5.93393 16.313 5.37146 16.8754C4.80899 17.4378 4.493 18.2007 4.493 18.9961V20.0217C3.83917 20.0557 3.37128 20.1297 2.96338 20.2997C1.98363 20.7055 1.20582 21.4833 0.803924 22.459C0.5 23.1947 0.5 24.1265 0.5 25.9979C0.5 27.8693 0.5 28.797 0.803924 29.5368C1.20982 30.5165 1.98763 31.2942 2.96338 31.6961C3.6992 32 4.62897 32 6.5025 32C8.37603 32 9.3018 32 10.0416 31.6961C11.0214 31.2902 11.7992 30.5125 12.2011 29.5368C12.505 28.801 12.505 27.8693 12.505 25.9979C12.505 24.1265 12.505 23.1987 12.2011 22.459C11.7953 21.4819 11.0188 20.7054 10.0416 20.2997C9.3058 19.9958 8.37603 19.9957 6.5025 19.9957V18.9961C6.5025 18.7309 6.60783 18.4767 6.79532 18.2892C6.98281 18.1017 7.2371 17.9964 7.50225 17.9964H25.4978C25.7629 17.9964 26.0172 18.1017 26.2047 18.2892C26.3922 18.4767 26.4975 18.7309 26.4975 18.9961V19.9957C24.634 19.9957 23.6982 19.9958 22.9584 20.2997C21.9786 20.7055 21.2008 21.4833 20.7989 22.459C20.495 23.1947 20.495 24.1265 20.495 25.9979C20.495 27.8693 20.495 28.797 20.7989 29.5368C21.2048 30.5165 21.9826 31.2942 22.9584 31.6961C23.6942 32 24.626 32 26.4975 32C28.369 32 29.2968 32 30.0366 31.6961C31.0164 31.2902 31.7942 30.5125 32.1961 29.5368C32.5 28.801 32.5 27.8693 32.5 25.9979C32.5 24.1265 32.5 23.1987 32.1961 22.459C31.7903 21.4819 31.0138 20.7054 30.0366 20.2997C29.6287 20.1317 29.1608 20.0557 28.507 20.0217V18.9961C28.507 18.2007 28.191 17.4378 27.6285 16.8754C27.0661 16.313 26.3032 15.997 25.5077 15.997H18.5095V11.9783C19.1633 11.9443 19.6312 11.8703 20.0391 11.7003C21.0189 11.2945 21.7967 10.5167 22.1986 9.54102C22.5025 8.80525 22.5025 7.87554 22.5025 6.00212C22.5025 4.12871 22.5025 3.203 22.1986 2.46323C21.7928 1.48614 21.0163 0.709678 20.0391 0.303905C19.3033 0 18.3735 0 16.5 0C14.6265 0 13.7007 0 12.9609 0.303905C11.9811 0.709778 11.2033 1.48753 10.8014 2.46323L10.7914 2.45723ZM2.71345 23.0508C2.4955 23.4787 2.4955 24.0385 2.4955 25.1501V26.7496C2.4955 27.8693 2.4955 28.4291 2.71345 28.849C2.9054 29.2249 3.21132 29.5308 3.58723 29.7227C4.01512 29.9406 4.57498 29.9406 5.6867 29.9406H7.2863C8.40602 29.9406 8.96588 29.9406 9.38578 29.7227C9.76169 29.5308 10.0676 29.2249 10.2596 28.849C10.4775 28.4211 10.4775 27.8613 10.4775 26.7496V25.1501C10.4775 24.0305 10.4775 23.4707 10.2596 23.0508C10.0679 22.6746 9.76199 22.3688 9.38578 22.1771C8.95789 21.9591 8.39803 21.9591 7.2863 21.9591H5.6867C4.56698 21.9591 4.00712 21.9591 3.58723 22.1771C3.21101 22.3688 2.90514 22.6746 2.71345 23.0508ZM22.4885 25.1501C22.4885 24.0305 22.4885 23.4707 22.7064 23.0508C22.8984 22.6749 23.2043 22.369 23.5802 22.1771C24.0081 21.9591 24.568 21.9591 25.6797 21.9591H27.2793C28.399 21.9591 28.9589 21.9591 29.3788 22.1771C29.7547 22.369 30.0606 22.6749 30.2526 23.0508C30.4705 23.4787 30.4705 24.0385 30.4705 25.1501V26.7496C30.4705 27.8693 30.4705 28.4291 30.2526 28.849C30.0609 29.2252 29.755 29.531 29.3788 29.7227C28.9509 29.9406 28.391 29.9406 27.2793 29.9406H25.6797C24.56 29.9406 24.0001 29.9406 23.5802 29.7227C23.204 29.531 22.8981 29.2252 22.7064 28.849C22.4885 28.4211 22.4885 27.8613 22.4885 26.7496V25.1501ZM12.7109 2.95708C12.493 3.38494 12.493 3.94477 12.493 5.05642V6.65592C12.493 7.77557 12.493 8.33539 12.7109 8.75526C12.9029 9.13115 13.2088 9.43705 13.5847 9.62899C14.0126 9.84692 14.5725 9.84692 15.6842 9.84692H17.2838C18.4035 9.84692 18.9634 9.84692 19.3833 9.62899C19.7592 9.43705 20.0651 9.13115 20.2571 8.75526C20.475 8.3274 20.475 7.76757 20.475 6.65592V5.05642C20.475 3.93677 20.475 3.37694 20.2571 2.95708C20.0654 2.58089 19.7595 2.27503 19.3833 2.08335C18.9554 1.86542 18.3955 1.86542 17.2838 1.86542H15.6842C14.5645 1.86542 14.0046 1.86542 13.5847 2.08335C13.2085 2.27503 12.9026 2.58089 12.7109 2.95708Z" fill="#E5E5E5"/>
                    </svg>
                    <%= Simulation.device_count(simulation) %>
                  </span>
                  <span class="text-gray-400">|</span>
                  <span>Created: <%= Calendar.strftime(simulation.updated_at, "%Y-%m-%d %H:%M") %></span>
                </p>
              </div>

              <div class="flex gap-2 z-10">
                <%= if running do %>
                  <a href={"/simulations/#{simulation.id}/devices"}
                     class="bg-blue-600 hover:bg-blue-500 text-white px-3 py-1 rounded text-sm">
                    View Live
                  </a>
                  <button phx-click="stop_simulation" phx-value-id={simulation.id}
                          disabled={is_stopping || is_starting}
                          class={"px-3 py-1 rounded text-sm text-white " <>
                                 if(is_stopping, do: "bg-yellow-500 cursor-not-allowed",
                                                   else: "bg-red-600 hover:bg-red-500")}>
                    <%= if is_stopping, do: "Stopping...", else: "Stop" %>
                  </button>
                <% else %>
                  <button phx-click="start_simulation" phx-value-id={simulation.id}
                          disabled={is_stopping || is_starting}
                          class={"px-3 py-1 rounded text-sm text-white " <>
                                 if(is_starting, do: "bg-yellow-500 cursor-not-allowed",
                                                   else: "bg-green-600 hover:bg-green-500")}>
                    <%= if is_starting, do: "Starting...", else: "Start" %>
                  </button>
                <% end %>

                <button phx-click="delete_simulation" phx-value-id={simulation.id}
                        class="bg-gray-500 hover:bg-gray-400 text-white px-3 py-1 rounded text-sm">
                  Delete
                </button>
              </div>
            </div>
          <% end %>
        </div>
      <% end %>

      <%= if @show_add_modal do %>
        <div class="fixed inset-0 bg-black/60 flex items-center justify-center z-50">
          <div class="bg-gray-800 rounded-lg p-6 w-full max-w-md shadow-xl">
            <h3 class="text-xl font-semibold mb-4">Add Simulation</h3>
            <form phx-submit="create_simulation" class="space-y-4">
              <div>
                <label class="block text-sm font-medium mb-1">Simulation Name</label>
                <input name="name" type="text" required
                       class="w-full bg-gray-700 border border-gray-600 rounded px-3 py-2 text-white focus:outline-none focus:ring focus:ring-blue-500" />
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
                <button type="button" phx-click="close_add_modal"
                        class="bg-gray-600 hover:bg-gray-500 text-white px-4 py-2 rounded">
                  Cancel
                </button>
                <button type="submit"
                        class="bg-blue-600 hover:bg-blue-500 text-white px-4 py-2 rounded">
                  Create
                </button>
              </div>
            </form>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # -- Filtering events --
  @impl true
  def handle_event("show_filters_modal", _params, socket) do
    {:noreply, assign(socket, show_filters_modal: true)}
  end

  @impl true
  def handle_event("close_filters_modal", _params, socket) do
    {:noreply, assign(socket, show_filters_modal: false)}
  end

  @impl true
  def handle_event("apply_simulation_filters", params, socket) do
    search_term = params["search_term"] || ""
    sort_by = params["sort_by"] || "name"
    sort_direction = params["sort_direction"] || "asc"

    # Apply backend filtering
    filtered_simulations = Simulations.list_simulations_with_filters(%{
      filters: %{search: search_term},
      sort_by: sort_by,
      sort_direction: sort_direction
    })

    {:noreply, assign(socket,
      search_term: search_term,
      sort_by: sort_by,
      sort_direction: sort_direction,
      simulations: filtered_simulations,
      show_filters_modal: false
    )}
  end

  @impl true
  def handle_event("search_change", %{"value" => search_term}, socket) do
    # Apply real-time filtering as user types
    filtered_simulations = Simulations.list_simulations_with_filters(%{
      filters: %{search: search_term},
      sort_by: socket.assigns.sort_by,
      sort_direction: socket.assigns.sort_direction
    })

    {:noreply, assign(socket,
      search_term: search_term,
      simulations: filtered_simulations
    )}
  end

  @impl true
  def handle_event("sort_change", %{"sort_by" => sort_by, "sort_direction" => sort_direction}, socket) do
    # Apply sorting
    filtered_simulations = Simulations.list_simulations_with_filters(%{
      filters: %{search: socket.assigns.search_term},
      sort_by: sort_by,
      sort_direction: sort_direction
    })

    {:noreply, assign(socket,
      sort_by: sort_by,
      sort_direction: sort_direction,
      simulations: filtered_simulations
    )}
  end

  @impl true
  def handle_event("clear_simulation_filters", _params, socket) do
    # Reset all filter values to default/empty state
    all_simulations = Simulations.list_simulations()

    {:noreply, assign(socket,
      search_term: "",
      sort_by: "name",
      sort_direction: "asc",
      simulations: all_simulations
    )}
  end
end
