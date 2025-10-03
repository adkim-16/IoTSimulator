defmodule AppWeb.AuthPlug do
  @moduledoc """
  Plug to check if user is authenticated.
  """

  import Plug.Conn
  import Phoenix.Controller
  alias AppBackend.Accounts

  def init(opts), do: opts

  def call(conn, _opts) do
    user_id = get_session(conn, :user_id)

    if user_id do
      case Accounts.get_user(user_id) do
        {:ok, user} ->
          assign(conn, :current_user, user)  # add user to request
        _ ->
          redirect_to_login(conn)
      end
    else
      redirect_to_login(conn)
    end
  end

  defp redirect_to_login(conn) do
    conn
    |> put_flash(:error, "You must be logged in to access this page")
    |> redirect(to: "/login")
    |> halt()
  end

  # Helper function to get current user from session
  def get_current_user(session) do
    case session["user_id"] do
      nil -> nil
      user_id -> AppBackend.Accounts.get_user!(user_id)
    end
  end
end
