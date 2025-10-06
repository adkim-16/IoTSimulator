defmodule IotSimulator.DeviceManager do
  @moduledoc """
  Manages IoT devices dynamically - can add/remove devices at runtime
  This will be controlled via MQTT messages from the Phoenix backend
  """

  use GenServer
  require Logger

  @doc """
  Starts the DeviceManager GenServer
  """
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: __MODULE__)
  end

  @doc """
  Initializes the DeviceManager state
  """
  @impl true
  def init(_) do
    # Start with 0 devices, let MQTT control the count
    {:ok,
     %{
       device_count: 0,
       next_device_id: 1,
       devices: %{}
     }}
  end

  @doc """
  Set total number of devices (removes all and adds new ones)
  """
  def set_device_count(count) when count >= 0 do
    GenServer.call(__MODULE__, {:set_device_count, count})
  end

  @doc """
  Get current device count
  """
  def device_count do
    GenServer.call(__MODULE__, :device_count)
  end

  @doc """
  Get device status information
  """
  def device_status do
    GenServer.call(__MODULE__, :device_status)
  end

  @doc """
  Handles setting device count, starting/stopping devices as needed
  """
  @impl true
  def handle_call({:set_device_count, count}, _from, state) do
    # Remove all existing devices
    Enum.each(state.devices, fn {_id, {pid, _info}} ->
      GenServer.stop(pid)
    end)

    # Start new devices
    new_devices =
      if count > 0 do
        start_devices(1, count, %{})
      else
        %{}
      end

    new_state = %{
      state
      | device_count: count,
        next_device_id: count + 1,
        devices: new_devices
    }

    Logger.info("Set device count to #{count}")
    {:reply, :ok, new_state}
  end

  @doc """
  Handles retrieving current device count
  """
  @impl true
  def handle_call(:device_count, _from, state) do
    {:reply, state.device_count, state}
  end

  @doc """
  Handles retrieving device status information
  """
  @impl true
  def handle_call(:device_status, _from, state) do
    device_info =
      Enum.map(state.devices, fn {id, {_pid, info}} ->
        %{
          id: id,
          status: "online",
          last_seen: info.last_seen,
          device_type: info.device_type,
          location: info.location
        }
      end)

    {:reply, device_info, state}
  end

  @doc """
  Starts devices with IDs from start_id to end_id, preserving existing devices
  """
  defp start_devices(start_id, end_id, existing_devices \\ %{}) when start_id <= end_id do
    Enum.reduce(start_id..end_id, existing_devices, fn id, acc ->
      case IotSimulator.Device.start_link(id) do
        {:ok, pid} ->
          device_info = %{
            last_seen: DateTime.utc_now(),
            device_type: Enum.random(["sensor_node", "gateway", "actuator"]),
            location: generate_location()
          }

          Map.put(acc, id, {pid, device_info})

        {:error, reason} ->
          Logger.error("Failed to start device #{id}: #{inspect(reason)}")
          acc
      end
    end)
  end

  @doc """
  Base case for starting devices when start_id > end_id
  """
  defp start_devices(_, _, existing_devices), do: existing_devices

  @doc """
  Generates a random location for a device
  """
  defp generate_location do
    locations = [
      "Building A - Floor 1",
      "Building A - Floor 2",
      "Building A - Floor 3",
      "Building B - Lab 101",
      "Building B - Lab 102",
      "Building B - Lab 103",
      "Outdoor - Parking Lot",
      "Outdoor - Garden",
      "Outdoor - Rooftop"
    ]

    Enum.random(locations)
  end
end
