defmodule AppBackend.SystemMetrics do
  use GenServer
  require Logger

  @update_interval 1000

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  def get_cpu_utilization do
    case GenServer.call(__MODULE__, :get_cpu, 1000) do
      {:ok, usage} -> usage
      _ -> 0.0
    end
  catch
    :exit, {:noproc, _} -> 0.0
  end

  @impl true
  def init(_state) do
    initial_reading = read_cpu_stat()
    schedule_update()
    {:ok, %{last_reading: initial_reading, cpu_usage: 0.0}}
  end

  @impl true
  def handle_call(:get_cpu, _from, state) do
    {:reply, {:ok, state.cpu_usage}, state}
  end

  @impl true
  def handle_info(:update_cpu, state) do
    current_reading = read_cpu_stat()
    cpu_usage = calculate_cpu_usage(state.last_reading, current_reading)
    schedule_update()
    {:noreply, %{last_reading: current_reading, cpu_usage: cpu_usage}}
  end

  defp schedule_update do
    Process.send_after(self(), :update_cpu, @update_interval)
  end

  defp read_cpu_stat do
    try do
      case File.read("/proc/stat") do
        {:ok, content} -> parse_cpu_line(content)
        {:error, _} -> nil
      end
    rescue
      _ -> nil
    end
  end

  defp parse_cpu_line(content) do
    lines = String.split(content, "\n")
    cpu_line = List.first(lines)

    if cpu_line && String.starts_with?(cpu_line, "cpu ") do
      parts = String.split(cpu_line, ~r/\s+/, trim: true)
      [_ | values] = parts

      if length(values) >= 4 do
        [user, nice, system, idle | _] = Enum.map(values, &String.to_integer/1)
        %{user: user, nice: nice, system: system, idle: idle}
      else
        nil
      end
    else
      nil
    end
  end

  defp calculate_cpu_usage(nil, _), do: 0.0
  defp calculate_cpu_usage(_, nil), do: 0.0

  defp calculate_cpu_usage(last, current) do
    last_total = last.user + last.nice + last.system + last.idle
    current_total = current.user + current.nice + current.system + current.idle

    last_used = last.user + last.nice + last.system
    current_used = current.user + current.nice + current.system

    total_diff = current_total - last_total
    used_diff = current_used - last_used

    if total_diff > 0 do
      usage = (used_diff / total_diff) * 100
      Float.round(usage, 1)
    else
      0.0
    end
  end
end
