defmodule AppWeb.PerformanceLive do
  use AppWeb, :live_view

  alias AppBackend.Simulations
  alias AppBackend.SystemMetrics
  alias AppWeb.DeviceControlLive.State

  @default_window "15m"
  @metric_interval 2_000
  @max_samples 150

  @impl true
  def mount(params, _session, socket) do
    simulation_id = Map.get(params, "sim")

    running_simulations =
      State.load_running_simulations()
      |> ensure_current_simulation(simulation_id)

    socket =
      socket
      |> assign(
        page_title: "Performance Dashboard",
        simulation_id: simulation_id,
        running_simulations: running_simulations,
        refresh_mode: :live,
        time_window: @default_window,
        zoom_level: 1.0,
        thresholds: %{warning: 75.0, critical: 90.0},
        hovered_sample: nil,
        drilldown_results: [],
        samples: [],
        latest_value: nil,
        ram_samples: [],
        ram_latest_value: nil,
        latency_samples: [],
        latency_latest_value: nil,
        mps_samples: [],
        mps_latest_value: nil,
        last_sample_time: nil,
        metric_interval: @metric_interval
      )

    if connected?(socket) do
      schedule_metric_poll()
    end

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    simulation_id = Map.get(params, "sim")

    {:noreply,
     socket
     |> assign(simulation_id: simulation_id)
     |> assign(running_simulations: refresh_simulation_list(simulation_id))}
  end

  @impl true
  def handle_event("set_window", %{"window" => window}, socket) do
    {:noreply, assign(socket, time_window: window)}
  end

  def handle_event("toggle_refresh", _params, socket) do
    new_mode = if socket.assigns.refresh_mode == :live, do: :paused, else: :live

    socket =
      socket
      |> assign(refresh_mode: new_mode)
      |> maybe_schedule_poll()

    {:noreply, socket}
  end

  def handle_event("zoom", %{"direction" => direction}, socket) do
    zoom =
      case direction do
        "in" -> min(socket.assigns.zoom_level * 1.25, 4.0)
        "out" -> max(socket.assigns.zoom_level / 1.25, 0.25)
        _ -> socket.assigns.zoom_level
      end

    {:noreply, assign(socket, zoom_level: Float.round(zoom, 2))}
  end

  def handle_event("update_threshold", %{"thresholds" => thresholds_params}, socket) do
    thresholds =
      socket.assigns.thresholds
      |> Map.merge(%{
        warning: parse_threshold(thresholds_params["warning"], socket.assigns.thresholds.warning),
        critical: parse_threshold(thresholds_params["critical"], socket.assigns.thresholds.critical)
      })

    {:noreply, assign(socket, thresholds: thresholds)}
  end

  def handle_event("select_sample", %{"sample" => sample_id}, socket) do
    drilldown_results = build_mock_drilldown(sample_id)

    {:noreply,
     socket
     |> assign(hovered_sample: sample_id)
     |> assign(drilldown_results: drilldown_results)}
  end

  def handle_event("select_simulation", %{"simulation_id" => simulation_id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/performance?sim=#{simulation_id}")}
  end

  def handle_event("navigate_live_view", _params, socket) do
    case socket.assigns.simulation_id do
      nil -> {:noreply, socket}
      "" -> {:noreply, socket}
      simulation_id -> {:noreply, push_navigate(socket, to: ~p"/simulations/#{simulation_id}/devices")}
    end
  end

  @impl true
  def handle_info(:poll_metrics, socket) do
    socket = maybe_schedule_poll(socket)

    cpu_value = SystemMetrics.get_cpu_utilization()
    ram_value = SystemMetrics.get_ram_utilization()
    latency_value = SystemMetrics.get_message_latency(socket.assigns.simulation_id)
    mps_value = SystemMetrics.get_messages_per_second(socket.assigns.simulation_id)
    timestamp = DateTime.utc_now()

    cpu_samples = append_sample(socket.assigns.samples, cpu_value, timestamp)
    ram_samples = append_sample(socket.assigns.ram_samples, ram_value, timestamp)
    latency_samples = append_sample(socket.assigns.latency_samples, latency_value, timestamp)
    mps_samples = append_sample(socket.assigns.mps_samples, mps_value, timestamp)

    {:noreply,
     socket
     |> assign(
       samples: cpu_samples,
       latest_value: cpu_value,
       ram_samples: ram_samples,
       ram_latest_value: ram_value,
       latency_samples: latency_samples,
       latency_latest_value: latency_value,
       mps_samples: mps_samples,
       mps_latest_value: mps_value,
       last_sample_time: timestamp
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6 text-gray-100">
        <div class="flex flex-wrap items-center justify-between gap-4">
          <div class="flex flex-wrap items-center gap-3">
            <h1 class="text-3xl font-bold">Performance Dashboard</h1>
            <form phx-change="select_simulation">
              <select
                name="simulation_id"
                class="bg-gray-800 border border-gray-600 text-white rounded-md px-3 py-2 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
              >
                <option value="">Select simulation…</option>
                <%= for simulation <- @running_simulations do %>
                  <option value={simulation.id} selected={simulation.id == to_string(@simulation_id)}>
                    <%= simulation.name %>
                  </option>
                <% end %>
              </select>
            </form>
          </div>

          <div class="flex items-center gap-3">
            <button
              class="bg-yellow-500 hover:bg-yellow-400 text-gray-900 font-semibold px-4 py-2 rounded shadow"
              phx-click="navigate_live_view"
            >
              Go to Live View
            </button>
            <button
              class="bg-gray-700 hover:bg-gray-600 px-4 py-2 rounded"
              phx-click="toggle_refresh"
            >
              <%= if @refresh_mode == :live, do: "Pause", else: "Resume" %>
            </button>
          </div>
        </div>

        <div class="grid gap-6 lg:grid-cols-[2fr_1fr]">
          <div class="space-y-4">
            <div class="flex flex-wrap items-center gap-3">
              <label class="text-sm uppercase tracking-wide text-gray-300">Window</label>
              <%= for window <- ["5m", "15m", "1h", "24h"] do %>
                <button
                  class={window_button_classes(window, @time_window)}
                  type="button"
                  phx-click="set_window"
                  phx-value-window={window}
                >
                  <%= window %>
                </button>
              <% end %>

              <div class="h-6 w-px bg-gray-700"></div>

              <button class="bg-gray-700 hover:bg-gray-600 px-3 py-1 rounded" phx-click="zoom" phx-value-direction="in">
                Zoom In
              </button>
              <button class="bg-gray-700 hover:bg-gray-600 px-3 py-1 rounded" phx-click="zoom" phx-value-direction="out">
                Zoom Out
              </button>

              <span class="text-xs text-gray-400">Zoom: <%= @zoom_level %>×</span>
            </div>

            <div class="rounded-lg border border-gray-700 bg-gray-900/60 p-6">
              <div class="flex justify-between items-center mb-4">
                <div>
                  <h2 class="text-xl font-semibold">CPU Utilization</h2>
                  <p class="text-xs text-gray-400">Percentage of total CPU capacity</p>
                </div>
                <span class="text-sm text-gray-400">
                  <%= if @latest_value do %>
                    Latest: <%= Float.round(@latest_value, 1) %>%
                  <% else %>
                    Waiting for samples…
                  <% end %>
                </span>
              </div>
              <div class="h-72 rounded bg-gray-800 border border-gray-700 flex items-center justify-center">
                <%= if Enum.empty?(@samples) do %>
                  <span class="text-gray-500 text-sm">Collecting CPU samples…</span>
                <% else %>
                  <svg viewBox="0 0 600 240" preserveAspectRatio="none" class="w-full h-full">
                    <g transform="translate(0,20)">
                      <rect width="600" height="200" fill="none" stroke="#1f2937" stroke-width="1" />
                      <%= for tick <- 0..4 do %>
                        <% percent = 100 - tick * 25 %>
                        <% y = tick * 50 %>
                        <line x1="0" x2="600" y1={y} y2={y} stroke="#374151" stroke-width="0.5" stroke-dasharray="4 6" />
                        <text x="-5" y={y + 4} fill="#9ca3af" font-size="10" text-anchor="end">
                          <%= percent %>%
                        </text>
                      <% end %>
                      <polyline
                        fill="none"
                        stroke="#60a5fa"
                        stroke-width="2"
                        stroke-linejoin="round"
                        stroke-linecap="round"
                        points={chart_points(@samples, 600, 200)}
                      />
                      <%= for {line_value, color} <- threshold_lines(@thresholds) do %>
                        <line
                          x1="0"
                          x2="600"
                          y1={line_value}
                          y2={line_value}
                          stroke={color}
                          stroke-dasharray="4 4"
                          stroke-width="1"
                        />
                      <% end %>
                      <text x="600" y="210" fill="#9ca3af" font-size="10" text-anchor="end">Time (most recent on the right)</text>
                    </g>
                  </svg>
                <% end %>
              </div>
              <div class="mt-4 flex flex-wrap items-center gap-4 text-xs text-gray-400">
                <span>Samples update every <%= @metric_interval / 1_000 %>s.</span>
                <div class="flex items-center gap-2">
                  <span class="inline-flex items-center gap-1"><span class="inline-block h-2 w-2 rounded-full bg-yellow-400"></span>Warning</span>
                  <span class="inline-flex items-center gap-1"><span class="inline-block h-2 w-2 rounded-full bg-red-400"></span>Critical</span>
                </div>
              </div>
            </div>

            <div class="rounded-lg border border-gray-700 bg-gray-900/60 p-6">
              <div class="flex justify-between items-center mb-4">
                <div>
                  <h2 class="text-xl font-semibold">RAM Utilization</h2>
                  <p class="text-xs text-gray-400">Percentage of total memory in use</p>
                </div>
                <span class="text-sm text-gray-400">
                  <%= if @ram_latest_value do %>
                    Latest: <%= Float.round(@ram_latest_value, 1) %>%
                  <% else %>
                    Waiting for samples…
                  <% end %>
                </span>
              </div>
              <div class="h-72 rounded bg-gray-800 border border-gray-700 flex items-center justify-center">
                <%= if Enum.empty?(@ram_samples) do %>
                  <span class="text-gray-500 text-sm">Collecting RAM samples…</span>
                <% else %>
                  <svg viewBox="0 0 600 240" preserveAspectRatio="none" class="w-full h-full">
                    <g transform="translate(0,20)">
                      <rect width="600" height="200" fill="none" stroke="#1f2937" stroke-width="1" />
                      <%= for tick <- 0..4 do %>
                        <% percent = 100 - tick * 25 %>
                        <% y = tick * 50 %>
                        <line x1="0" x2="600" y1={y} y2={y} stroke="#374151" stroke-width="0.5" stroke-dasharray="4 6" />
                        <text x="-5" y={y + 4} fill="#9ca3af" font-size="10" text-anchor="end">
                          <%= percent %>%
                        </text>
                      <% end %>
                      <polyline
                        fill="none"
                        stroke="#34d399"
                        stroke-width="2"
                        stroke-linejoin="round"
                        stroke-linecap="round"
                        points={chart_points(@ram_samples, 600, 200)}
                      />
                      <text x="600" y="210" fill="#9ca3af" font-size="10" text-anchor="end">Time (most recent on the right)</text>
                    </g>
                  </svg>
                <% end %>
              </div>
              <div class="mt-4 flex flex-wrap items-center gap-4 text-xs text-gray-400">
                <span>Samples update every <%= @metric_interval / 1_000 %>s.</span>
              </div>
            </div>

            <div class="rounded-lg border border-gray-700 bg-gray-900/60 p-6">
              <div class="flex justify-between items-center mb-4">
                <div>
                  <h2 class="text-xl font-semibold">Message Latency</h2>
                  <p class="text-xs text-gray-400">Average time for message processing (milliseconds)</p>
                </div>
                <span class="text-sm text-gray-400">
                  <%= if @latency_latest_value do %>
                    Latest: <%= Float.round(@latency_latest_value, 1) %>ms
                  <% else %>
                    Waiting for samples…
                  <% end %>
                </span>
              </div>
              <div class="h-72 rounded bg-gray-800 border border-gray-700 flex items-center justify-center">
                <%= if Enum.empty?(@latency_samples) do %>
                  <span class="text-gray-500 text-sm">Collecting latency samples…</span>
                <% else %>
                  <svg viewBox="0 0 600 240" preserveAspectRatio="none" class="w-full h-full">
                    <g transform="translate(0,20)">
                      <rect width="600" height="200" fill="none" stroke="#1f2937" stroke-width="1" />
                      <%= for tick <- 0..4 do %>
                        <% max_latency = max_value(@latency_samples) %>
                        <% value = max_latency - (tick * max_latency / 4) %>
                        <% y = tick * 50 %>
                        <line x1="0" x2="600" y1={y} y2={y} stroke="#374151" stroke-width="0.5" stroke-dasharray="4 6" />
                        <text x="-5" y={y + 4} fill="#9ca3af" font-size="10" text-anchor="end">
                          <%= Float.round(value, 0) %>ms
                        </text>
                      <% end %>
                      <polyline
                        fill="none"
                        stroke="#a78bfa"
                        stroke-width="2"
                        stroke-linejoin="round"
                        stroke-linecap="round"
                        points={chart_points_scaled(@latency_samples, 600, 200)}
                      />
                      <text x="600" y="210" fill="#9ca3af" font-size="10" text-anchor="end">Time (most recent on the right)</text>
                    </g>
                  </svg>
                <% end %>
              </div>
              <div class="mt-4 flex flex-wrap items-center gap-4 text-xs text-gray-400">
                <span>Samples update every <%= @metric_interval / 1_000 %>s.</span>
              </div>
            </div>

            <div class="rounded-lg border border-gray-700 bg-gray-900/60 p-6">
              <div class="flex justify-between items-center mb-4">
                <div>
                  <h2 class="text-xl font-semibold">Messages Per Second</h2>
                  <p class="text-xs text-gray-400">Throughput of message processing</p>
                </div>
                <span class="text-sm text-gray-400">
                  <%= if @mps_latest_value do %>
                    Latest: <%= Float.round(@mps_latest_value, 1) %> msg/s
                  <% else %>
                    Waiting for samples…
                  <% end %>
                </span>
              </div>
              <div class="h-72 rounded bg-gray-800 border border-gray-700 flex items-center justify-center">
                <%= if Enum.empty?(@mps_samples) do %>
                  <span class="text-gray-500 text-sm">Collecting throughput samples…</span>
                <% else %>
                  <svg viewBox="0 0 600 240" preserveAspectRatio="none" class="w-full h-full">
                    <g transform="translate(0,20)">
                      <rect width="600" height="200" fill="none" stroke="#1f2937" stroke-width="1" />
                      <%= for tick <- 0..4 do %>
                        <% max_mps = max_value(@mps_samples) %>
                        <% value = max_mps - (tick * max_mps / 4) %>
                        <% y = tick * 50 %>
                        <line x1="0" x2="600" y1={y} y2={y} stroke="#374151" stroke-width="0.5" stroke-dasharray="4 6" />
                        <text x="-5" y={y + 4} fill="#9ca3af" font-size="10" text-anchor="end">
                          <%= Float.round(value, 0) %>
                        </text>
                      <% end %>
                      <polyline
                        fill="none"
                        stroke="#fb923c"
                        stroke-width="2"
                        stroke-linejoin="round"
                        stroke-linecap="round"
                        points={chart_points_scaled(@mps_samples, 600, 200)}
                      />
                      <text x="600" y="210" fill="#9ca3af" font-size="10" text-anchor="end">Time (most recent on the right)</text>
                    </g>
                  </svg>
                <% end %>
              </div>
              <div class="mt-4 flex flex-wrap items-center gap-4 text-xs text-gray-400">
                <span>Samples update every <%= @metric_interval / 1_000 %>s.</span>
              </div>
            </div>

            <div class="rounded-lg border border-gray-700 bg-gray-900/60 p-6 space-y-4">
              <h3 class="text-lg font-semibold">Thresholds</h3>
              <form phx-submit="update_threshold" phx-change="update_threshold">
                <div class="grid gap-4 md:grid-cols-2">
                  <label class="flex flex-col gap-1 text-sm">
                    <span>Warning (%)</span>
                    <input
                      type="number"
                      name="thresholds[warning]"
                      min="0"
                      max="100"
                      value={@thresholds.warning}
                      class="bg-gray-800 border border-gray-700 rounded px-3 py-2 focus:outline-none focus:ring-2 focus:ring-blue-500"
                    />
                  </label>
                  <label class="flex flex-col gap-1 text-sm">
                    <span>Critical (%)</span>
                    <input
                      type="number"
                      name="thresholds[critical]"
                      min="0"
                      max="100"
                      value={@thresholds.critical}
                      class="bg-gray-800 border border-gray-700 rounded px-3 py-2 focus:outline-none focus:ring-2 focus:ring-red-500"
                    />
                  </label>
                </div>
              </form>
            </div>
          </div>

          <div class="space-y-4">
            <div class="rounded-lg border border-gray-700 bg-gray-900/60 p-4">
              <h3 class="text-lg font-semibold mb-3">Drill-down</h3>

              <%= if @hovered_sample do %>
                <p class="text-sm text-gray-300">Sample: <%= @hovered_sample %></p>
                <ul class="mt-3 space-y-2 text-sm text-gray-300">
                  <%= for item <- @drilldown_results do %>
                    <li class="flex justify-between">
                      <span><%= item.label %></span>
                      <span><%= item.value %>%</span>
                    </li>
                  <% end %>
                </ul>
              <% else %>
                <p class="text-sm text-gray-400">Select a point on the chart to see contributing processes/hosts.</p>
              <% end %>
            </div>

            <div class="rounded-lg border border-gray-700 bg-gray-900/60 p-4 space-y-3">
              <h3 class="text-lg font-semibold">Series Controls</h3>
              <p class="text-sm text-gray-400">Series toggles will appear here when metrics are connected.</p>
            </div>
          </div>
        </div>
      </div>
    """
  end

  defp parse_threshold(value, fallback) do
    case Float.parse(to_string(value || "")) do
      {float, _} ->
        float
        |> max(0.0)
        |> min(100.0)
        |> Float.round(1)

      :error -> fallback
    end
  end

  defp build_mock_drilldown(nil), do: []

  defp build_mock_drilldown(sample) do
    [
      %{label: "Process alpha", value: 32.5},
      %{label: "Process beta", value: 21.3},
      %{label: "Process gamma", value: 18.8},
      %{label: "Process delta", value: 12.4},
      %{label: "Process epsilon", value: 8.1}
    ]
    |> Enum.map(fn item -> Map.put(item, :label, "#{item.label} @ sample #{sample}") end)
  end

  defp ensure_current_simulation(list, nil), do: list
  defp ensure_current_simulation(list, ""), do: list

  defp ensure_current_simulation(list, simulation_id) do
    simulation_id_str = to_string(simulation_id)

    if Enum.any?(list, &(&1.id == simulation_id_str)) do
      list
    else
      case Simulations.get_simulation(simulation_id) do
        nil -> list
        simulation ->
          [%{id: simulation_id_str, name: simulation.name || "Simulation #{simulation_id_str}"} | list]
          |> Enum.uniq_by(& &1.id)
          |> Enum.sort_by(&String.downcase(&1.name))
      end
    end
  end

  defp refresh_simulation_list(simulation_id) do
    State.load_running_simulations()
    |> ensure_current_simulation(simulation_id)
  end

  defp window_button_classes(window, current_window) do
    base = "px-3 py-1 rounded border text-sm"

    if window == current_window do
      base <> " bg-blue-600 border-blue-500"
    else
      base <> " bg-gray-800 border-gray-700 hover:bg-gray-700"
    end
  end

  defp maybe_schedule_poll(socket) do
    if connected?(socket) and socket.assigns.refresh_mode == :live do
      schedule_metric_poll()
    end

    socket
  end

  defp schedule_metric_poll do
    Process.send_after(self(), :poll_metrics, @metric_interval)
  end

  defp append_sample(samples, value, timestamp) do
    updated = samples ++ [%{value: value, timestamp: timestamp}]

    if length(updated) > @max_samples do
      Enum.take(updated, -@max_samples)
    else
      updated
    end
  end

  defp chart_points(samples, width, height) do
    max_index = max(length(samples) - 1, 1)

    samples
    |> Enum.with_index()
    |> Enum.map(fn {%{value: value}, index} ->
      x = if max_index == 0, do: 0, else: index / max_index * width
      clamped = value |> max(0.0) |> min(100.0)
      y = height - (clamped / 100.0 * height)
      "#{Float.round(x, 2)},#{Float.round(y, 2)}"
    end)
    |> Enum.join(" ")
  end

  defp chart_points_scaled(samples, width, height) do
    return_empty = fn -> "0,#{height}" end

    case samples do
      [] -> return_empty.()
      _ ->
        max_val = max_value(samples)

        if max_val == 0 do
          return_empty.()
        else
          max_index = max(length(samples) - 1, 1)

          samples
          |> Enum.with_index()
          |> Enum.map(fn {%{value: value}, index} ->
            x = if max_index == 0, do: 0, else: index / max_index * width
            normalized = value / max_val
            y = height - (normalized * height)
            "#{Float.round(x, 2)},#{Float.round(y, 2)}"
          end)
          |> Enum.join(" ")
        end
    end
  end

  defp max_value([]), do: 1.0
  defp max_value(samples) do
    samples
    |> Enum.map(& &1.value)
    |> Enum.max()
    |> max(1.0)
  end

  defp threshold_lines(%{warning: warning, critical: critical}) do
    [
      {threshold_position(warning), "#facc15"},
      {threshold_position(critical), "#f87171"}
    ]
  end

  defp threshold_lines(_), do: []

  defp threshold_position(value) do
    clamped = value |> max(0.0) |> min(100.0)
    10 + (200 - (clamped / 100.0 * 200))
  end
end
