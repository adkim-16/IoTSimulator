defmodule AppWeb.AuthPlugTest do
  use AppWeb.ConnCase, async: true

  alias AppWeb.AuthPlug
  alias AppBackend.Accounts

  setup do
    # Create a test user
    {:ok, user} =
      Accounts.create_user(%{
        username: "plugtest",
        password: "testpass123"
      })

    %{user: user}
  end

  describe "init/1" do
    test "returns the options passed to it" do
      opts = [some: :option]
      assert AuthPlug.init(opts) == opts
    end

    test "returns empty list when no options" do
      assert AuthPlug.init([]) == []
    end
  end

  describe "call/2 - authenticated user" do
    test "assigns current_user when user_id is in session", %{conn: conn, user: user} do
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_id, user.id)
        |> AuthPlug.call([])

      assert conn.assigns.current_user.id == user.id
      assert conn.assigns.current_user.username == user.username
      refute conn.halted
    end

    test "allows request to proceed when authenticated", %{conn: conn, user: user} do
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_id, user.id)
        |> AuthPlug.call([])

      refute conn.halted
      assert conn.assigns[:current_user]
    end
  end

  describe "call/2 - unauthenticated user" do
    test "redirects to login when no user_id in session", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> fetch_flash()
        |> AuthPlug.call([])

      assert redirected_to(conn) == "/login"
      assert conn.halted
    end

    test "redirects to login when user_id is nil", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_id, nil)
        |> fetch_flash()
        |> AuthPlug.call([])

      assert redirected_to(conn) == "/login"
      assert conn.halted
    end

    test "redirects to login when user does not exist", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_id, 999_999)
        |> fetch_flash()
        |> AuthPlug.call([])

      assert redirected_to(conn) == "/login"
      assert conn.halted
    end

    test "halts the connection when redirecting", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> fetch_flash()
        |> AuthPlug.call([])

      assert conn.halted
    end
  end

  describe "get_current_user/1" do
    test "returns user when user_id exists in session", %{user: user} do
      session = %{"user_id" => user.id}

      result = AuthPlug.get_current_user(session)

      assert result.id == user.id
      assert result.username == user.username
    end

    test "returns nil when user_id is not in session" do
      session = %{}

      result = AuthPlug.get_current_user(session)

      assert result == nil
    end

    test "returns nil when user_id is nil in session" do
      session = %{"user_id" => nil}

      result = AuthPlug.get_current_user(session)

      assert result == nil
    end
  end
end
