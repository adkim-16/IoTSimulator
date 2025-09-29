defmodule AppWeb.AuthController do
  use AppWeb, :controller
  alias AppBackend.Accounts
  require Logger
  #login tag is used to render login page
  def login(conn, _params) do
    render(conn, :login)
  end

  # just regular phoenix controller, not a liveview
  # login page does not need to be a liveview since it does not have much real time updates, state managment
  # flow-->User enters credentials → Form submits → Server validates → Redirect to /simulations



#this method is called when user submits login form
# it authenticates the user and sets the user_id in the session
# if authentication is successful, it redirects to the simulations page
# if authentication is unsuccessful, it renders the login page with an error message
#this way when we can login and logout and see the previous simulations associated with user in ui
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
