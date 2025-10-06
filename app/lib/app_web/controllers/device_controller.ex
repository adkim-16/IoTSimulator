defmodule AppWeb.DeviceController do
  use AppWeb, :controller

  @doc """
  Set device count via MQTT for a specific simulation
  """
  def set_device_count(conn, %{"sim_id" => sim_id, "count" => count_str}) do
    case Integer.parse(count_str) do
      {count, ""} when count >= 0 ->
        case AppBackend.MQTT.Publisher.set_device_count(sim_id, count) do
          {:ok, :published} ->
            json(conn, %{
              status: "success",
              message: "Device count command sent",
              count: count,
              simulation_id: sim_id
            })

          {:error, reason} ->
            conn
            |> put_status(:service_unavailable)
            |> json(%{
              status: "error",
              message: "Failed to send command to simulation #{sim_id}",
              error: inspect(reason)
            })
        end

      _ ->
        conn
        |> put_status(:bad_request)
        |> json(%{
          status: "error",
          message: "Invalid device count. Must be a non-negative integer."
        })
    end
  end

  @doc """
  Get current device count for a specific simulation
  """
  def get_device_count(conn, %{"sim_id" => sim_id}) do
    case AppBackend.MQTT.Publisher.get_device_count(sim_id) do
      {:ok, :published} ->
        json(conn, %{
          status: "success",
          message: "Device count request sent",
          simulation_id: sim_id
        })

      {:error, reason} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          status: "error",
          message: "Failed to request device count for simulation #{sim_id}",
          error: inspect(reason)
        })
    end
  end

  @doc """
  Get device status (placeholder)
  """
  def get_device_status(conn, %{"sim_id" => sim_id}) do
    # Eventually replace this with logic to fetch real-time device status from PubSub or DB
    json(conn, %{
      status: "success",
      devices: [],
      simulation_id: sim_id,
      message: "Device status endpoint (to be implemented with MQTT updates)"
    })
  end
end
