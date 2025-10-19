defmodule AppWeb.PageControllerTest do
  use AppWeb.ConnCase, async: true

  describe "GET /" do
    test "redirects to login page", %{conn: conn} do
      conn = get(conn, ~p"/")
      assert redirected_to(conn) == "/login"
    end

    test "does not render home page directly", %{conn: conn} do
      conn = get(conn, ~p"/")
      refute html_response(conn, 302) =~ "Home"
    end
  end
end
