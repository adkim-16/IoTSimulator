defmodule AppWeb.DeviceControlLive.Pagination do
  @moduledoc """
  Handles pagination logic for device lists.
  """

  def next_page(socket) do
    if socket.assigns.current_page < socket.assigns.total_pages do
      new_page = socket.assigns.current_page + 1

      paginated_list =
        paginate_list(socket.assigns.all_devices, new_page, socket.assigns.page_size)

      Phoenix.Component.assign(socket, current_page: new_page, device_value_list: paginated_list)
    else
      socket
    end
  end

  def prev_page(socket) do
    if socket.assigns.current_page > 1 do
      new_page = socket.assigns.current_page - 1

      paginated_list =
        paginate_list(socket.assigns.all_devices, new_page, socket.assigns.page_size)

      Phoenix.Component.assign(socket, current_page: new_page, device_value_list: paginated_list)
    else
      socket
    end
  end

  def paginate_list(list, page, page_size) do
    offset = (page - 1) * page_size
    list |> Enum.drop(offset) |> Enum.take(page_size)
  end
end
