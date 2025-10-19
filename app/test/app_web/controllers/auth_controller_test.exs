defmodule AppWeb.AuthControllerTest do
  use AppWeb.ConnCase, async: true

  alias AppBackend.Accounts

  setup do
    # Create a test user
    {:ok, user} =
      Accounts.create_user(%{
        username: "testuser",
        password: "testpassword123"
      })

    %{user: user}
  end

  describe "GET /login" do
    test "renders login page", %{conn: conn} do
      conn = get(conn, ~p"/login")
      assert html_response(conn, 200) =~ "Login"
    end

    test "login page contains form elements", %{conn: conn} do
      conn = get(conn, ~p"/login")
      response = html_response(conn, 200)

      assert response =~ "username"
      assert response =~ "password"
    end
  end

  describe "POST /authenticate" do
    test "authenticates user with valid credentials and redirects", %{conn: conn, user: user} do
      conn =
        post(conn, ~p"/auth/authenticate", %{
          "username" => user.username,
          "password" => "testpassword123"
        })

      assert redirected_to(conn) == "/simulations"
      assert get_session(conn, :user_id) == user.id
    end

    test "sets user_id in session on successful login", %{conn: conn, user: user} do
      conn =
        post(conn, ~p"/auth/authenticate", %{
          "username" => user.username,
          "password" => "testpassword123"
        })

      assert get_session(conn, :user_id) == user.id
    end

    test "shows error with invalid username", %{conn: conn} do
      conn =
        post(conn, ~p"/auth/authenticate", %{
          "username" => "nonexistent",
          "password" => "wrongpassword"
        })

      # Returns login page (200) instead of redirecting
      assert html_response(conn, 200)
      refute get_session(conn, :user_id)
    end

    test "shows error with invalid password", %{conn: conn, user: user} do
      conn =
        post(conn, ~p"/auth/authenticate", %{
          "username" => user.username,
          "password" => "wrongpassword"
        })

      # Returns login page (200) instead of redirecting
      assert html_response(conn, 200)
      refute get_session(conn, :user_id)
    end

    test "shows error with empty credentials", %{conn: conn} do
      conn =
        post(conn, ~p"/auth/authenticate", %{
          "username" => "",
          "password" => ""
        })

      # Returns login page (200) instead of redirecting
      assert html_response(conn, 200)
      refute get_session(conn, :user_id)
    end
  end

  describe "POST /logout" do
    test "redirects to login page after logout", %{conn: conn} do
      conn = post(conn, ~p"/logout")

      assert redirected_to(conn) == "/login"
    end

    test "handles logout when not logged in", %{conn: conn} do
      conn = post(conn, ~p"/logout")

      assert redirected_to(conn) == "/login"
    end
  end
end
