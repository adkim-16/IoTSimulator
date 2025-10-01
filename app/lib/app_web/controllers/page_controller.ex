defmodule AppWeb.PageController do
  use AppWeb, :controller

  def home(conn, _params) do
    # Redirect to login page
    redirect(conn, to: "/login")
  end
end
