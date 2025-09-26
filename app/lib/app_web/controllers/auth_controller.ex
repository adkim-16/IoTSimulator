defmodule AppWeb.AuthController do
  use AppWeb, :controller
  alias AppBackend.Accounts
  require Logger

  def login(conn, _params) do
    render(conn, :login)
  end

  def authenticate(conn, %{"username" => username, "password" => password}) do
    Logger.info("Authentication attempt for user: #{username}")

    case Accounts.authenticate_user(username, password) do
      {:ok, user} ->
        Logger.info("Authentication successful for user: #{user.username}")
        conn
        |> put_session(:user_id, user.id)
        |> put_flash(:info, "Welcome back, #{user.username}!")
        |> redirect(to: "/simulations")

      {:error, :invalid_credentials} ->
        Logger.warning("Authentication failed for user: #{username}")
        conn
        |> put_flash(:error, "Invalid username or password")
        |> render(:login)
    end
  end

  def logout(conn, _params) do
    conn
    |> clear_session()
    |> put_flash(:info, "You have been logged out")
    |> redirect(to: "/login")
  end
end
