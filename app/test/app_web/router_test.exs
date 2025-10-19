defmodule AppWeb.RouterTest do
  use AppWeb.ConnCase, async: true

  alias AppBackend.Accounts

  setup do
    {:ok, user} =
      Accounts.create_user(%{
        username: "routertest",
        password: "testpass123"
      })

    %{user: user}
  end

  describe "public routes" do
    test "GET / is accessible", %{conn: conn} do
      conn = get(conn, "/")
      assert redirected_to(conn) == "/login"
    end

    test "GET /login is accessible", %{conn: conn} do
      conn = get(conn, "/login")
      assert html_response(conn, 200)
    end

    test "POST /auth/authenticate is accessible", %{conn: conn} do
      conn = post(conn, "/auth/authenticate", %{"username" => "test", "password" => "test"})
      # Should render login page with error or redirect
      assert conn.status in [200, 302]
    end

    test "POST /logout is accessible", %{conn: conn} do
      conn = post(conn, "/logout")
      assert redirected_to(conn) == "/login"
    end

    test "DELETE /logout is accessible", %{conn: conn} do
      conn = delete(conn, "/logout")
      assert redirected_to(conn) == "/login"
    end
  end

  describe "protected routes without authentication" do
    test "GET /simulations redirects to login", %{conn: conn} do
      conn = get(conn, "/simulations")
      assert redirected_to(conn) == "/login"
    end

    test "POST /simulations/:sim_id/devices/set_count redirects to login", %{conn: conn} do
      conn = post(conn, "/simulations/1/devices/set_count", %{"count" => "5"})
      assert redirected_to(conn) == "/login"
    end

    test "GET /simulations/:sim_id/devices/get_count redirects to login", %{conn: conn} do
      conn = get(conn, "/simulations/1/devices/get_count")
      assert redirected_to(conn) == "/login"
    end

    test "GET /simulations/:sim_id/devices/status redirects to login", %{conn: conn} do
      conn = get(conn, "/simulations/1/devices/status")
      assert redirected_to(conn) == "/login"
    end
  end

  describe "protected routes with authentication" do
    test "GET /simulations is accessible when authenticated", %{conn: conn, user: user} do
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_id, user.id)
        |> get("/simulations")

      # LiveView will respond with 200
      assert html_response(conn, 200)
    end

    test "GET /simulations/:sim/devices is accessible when authenticated", %{conn: conn, user: user} do
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_id, user.id)
        |> get("/simulations/1/devices")

      # LiveView will respond with 200
      assert html_response(conn, 200)
    end
  end
end
