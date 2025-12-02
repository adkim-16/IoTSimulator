defmodule AppBackend.SystemMetrics do
  use GenServer
  require Logger

  alias AppBackend.Simulations.SimulationState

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

  def get_ram_utilization do
    case GenServer.call(__MODULE__, :get_ram, 1000) do
      {:ok, usage} -> usage
      _ -> 0.0
    end
  catch
    :exit, {:noproc, _} -> 0.0
  end

  @doc """
  Get average message latency in milliseconds for a specific simulation.
  Returns 0.0 if no simulation_id is provided or simulation not found.
  """
  def get_message_latency(simulation_id \\ nil)

  def get_message_latency(nil), do: 0.0

  def get_message_latency(simulation_id) when is_binary(simulation_id) or is_integer(simulation_id) do
    case SimulationState.get_message_metrics(simulation_id) do
      {:ok, metrics} -> metrics.average_latency_ms
      {:error, _} -> 0.0
    end
  rescue
    _ -> 0.0
  end

  @doc """
  Get messages per second for a specific simulation.
  Returns 0.0 if no simulation_id is provided or simulation not found.
  """
  def get_messages_per_second(simulation_id \\ nil)

  def get_messages_per_second(nil), do: 0.0

  def get_messages_per_second(simulation_id) when is_binary(simulation_id) or is_integer(simulation_id) do
    case SimulationState.get_message_metrics(simulation_id) do
      {:ok, metrics} -> metrics.messages_per_second
      {:error, _} -> 0.0
    end
  rescue
    _ -> 0.0
  end

  @impl true
  def init(_state) do
    initial_cpu = read_cpu_stat()
    initial_ram = read_ram_usage()
    schedule_update()
    {:ok, %{last_cpu: initial_cpu, cpu_usage: 0.0, ram_usage: initial_ram}}
  end

  @impl true
  def handle_call(:get_cpu, _from, state) do
    {:reply, {:ok, state.cpu_usage}, state}
  end

  @impl true
  def handle_call(:get_ram, _from, state) do
    {:reply, {:ok, state.ram_usage}, state}
  end

  @impl true
  def handle_info(:update_cpu, state) do
    current_reading = read_cpu_stat()
    cpu_usage = calculate_cpu_usage(state.last_cpu, current_reading)
    ram_usage = read_ram_usage()
    schedule_update()
    {:noreply, %{state | last_cpu: current_reading, cpu_usage: cpu_usage, ram_usage: ram_usage}}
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

  defp read_ram_usage do
    with {:ok, content} <- File.read("/proc/meminfo") do
      parse_meminfo(content)
    else
      _ -> 0.0
    end
  rescue
    _ -> 0.0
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

  defp parse_meminfo(content) do
    meminfo =
      content
      |> String.split("\n", trim: true)
      |> Enum.reduce(%{}, fn line, acc ->
        case String.split(line, ~r/\s+/, trim: true) do
          [key, value | _] ->
            case Integer.parse(value) do
              {int, _} -> Map.put(acc, key, int)
              :error -> acc
            end

          _ ->
            acc
        end
      end)

    with total when is_integer(total) and total > 0 <- Map.get(meminfo, "MemTotal:"),
         available when is_integer(available) and available >= 0 <- Map.get(meminfo, "MemAvailable:") do
      used = total - available
      used
      |> Kernel./(total)
      |> Kernel.*(100)
      |> Float.round(1)
    else
      _ -> 0.0
    end
  end
end
