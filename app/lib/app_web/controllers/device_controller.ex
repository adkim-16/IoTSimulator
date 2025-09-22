defmodule AppWeb.DeviceController do
  use AppWeb, :controller

  @doc """
    Set device count via MQTT
  """
  def set_device_count(conn, %{"count" => count_str}) do
    case Integer.parse(count_str) do
      {count, ""} when count >= 0 ->
        case AppBackend.MQTTPublisher.set_device_count(count) do
          {:ok, :published} ->
            json(conn, %{
              status: "success",
              message: "Device count command sent",
              count: count
            })
          {:error, reason} ->
            conn
            |> put_status(:service_unavailable)
            |> json(%{
              status: "error",
              message: "Failed to send command to IoT simulation",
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
    Get current device count
  """
  def get_device_count(conn, _params) do
    case AppBackend.MQTTPublisher.get_device_count do
      {:ok, :published} ->
        json(conn, %{
          status: "success",
          message: "Device count request sent"
        })
      {:error, reason} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          status: "error",
          message: "Failed to request device count",
          error: inspect(reason)
        })
    end
  end

  @doc """
    Get device status (placeholder for now)
  """
  def get_device_status(conn, _params) do
    # This would typically get status from a database or cache
    # For now, return a placeholder response
    json(conn, %{
      status: "success",
      devices: [],
      message: "Device status endpoint - will be implemented with MQTT status updates"
    })
  end
end
