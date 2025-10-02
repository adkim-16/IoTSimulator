defmodule AppBackend.AccountsTest do
  use AppBackend.DataCase, async: true
  alias AppBackend.Accounts
  alias AppBackend.Accounts.User

  describe "authenticate_user/2" do
    test "returns user with valid credentials" do
      user = insert_user(%{username: "testuser", password: "password123"})

      assert {:ok, authenticated_user} = Accounts.authenticate_user("testuser", "password123")
      assert authenticated_user.id == user.id
      assert authenticated_user.username == user.username
    end

    test "returns error with invalid username" do
      assert {:error, :invalid_credentials} = Accounts.authenticate_user("nonexistent", "password123")
    end

    test "returns error with invalid password" do
      user = insert_user(%{username: "testuser", password: "password123"})

      assert {:error, :invalid_credentials} = Accounts.authenticate_user("testuser", "wrongpassword")
    end

    test "returns error with nil username" do
      assert {:error, :invalid_credentials} = Accounts.authenticate_user(nil, "password123")
    end

    test "returns error with empty password" do
      user = insert_user(%{username: "testuser", password: "password123"})

      assert {:error, :invalid_credentials} = Accounts.authenticate_user("testuser", "")
    end
  end

  describe "get_user!/1" do
    test "returns user when exists" do
      user = insert_user(%{username: "testuser", password: "password123"})
      retrieved_user = Accounts.get_user!(user.id)

      assert retrieved_user.id == user.id
      assert retrieved_user.username == user.username
    end

    test "raises when user not found" do
      assert_raise Ecto.NoResultsError, fn ->
        Accounts.get_user!(999)
      end
    end
  end

  describe "get_user/1" do
    test "returns {:ok, user} when user exists" do
      user = insert_user(%{username: "testuser", password: "password123"})

      assert {:ok, retrieved_user} = Accounts.get_user(user.id)
      assert retrieved_user.id == user.id
      assert retrieved_user.username == user.username
    end

    test "returns {:error, :not_found} when user does not exist" do
      assert {:error, :not_found} = Accounts.get_user(999)
    end
  end

  describe "get_user_by_username/1" do
    test "returns user when username exists" do
      user = insert_user(%{username: "testuser", password: "password123"})
      retrieved_user = Accounts.get_user_by_username("testuser")

      assert retrieved_user.id == user.id
      assert retrieved_user.username == user.username
    end

    test "returns nil when username does not exist" do
      assert Accounts.get_user_by_username("nonexistent") == nil
    end

    test "returns nil for nil username" do
      assert Accounts.get_user_by_username(nil) == nil
    end
  end

  describe "User changeset/2" do
    test "valid changeset with valid attributes" do
      attrs = %{username: "testuser", password: "password123"}
      changeset = User.changeset(%User{}, attrs)

      assert changeset.valid?
      assert changeset.changes.username == "testuser"
      assert changeset.changes.password == "password123"
      assert changeset.changes.password_hash
    end

    test "invalid changeset with missing username" do
      attrs = %{password: "password123"}
      changeset = User.changeset(%User{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).username
    end

    test "invalid changeset with missing password" do
      attrs = %{username: "testuser"}
      changeset = User.changeset(%User{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).password
    end

    test "invalid changeset with short username" do
      attrs = %{username: "ab", password: "password123"}
      changeset = User.changeset(%User{}, attrs)

      refute changeset.valid?
      assert "should be at least 3 character(s)" in errors_on(changeset).username
    end

    test "invalid changeset with long username" do
      long_username = String.duplicate("a", 101)
      attrs = %{username: long_username, password: "password123"}
      changeset = User.changeset(%User{}, attrs)

      refute changeset.valid?
      assert "should be at most 100 character(s)" in errors_on(changeset).username
    end

    test "invalid changeset with short password" do
      attrs = %{username: "testuser", password: "ab"}
      changeset = User.changeset(%User{}, attrs)

      refute changeset.valid?
      assert "should be at least 3 character(s)" in errors_on(changeset).password
    end

    test "invalid changeset with duplicate username" do
      insert_user(%{username: "testuser", password: "password123"})
      attrs = %{username: "testuser", password: "password456"}

      assert_raise Ecto.InvalidChangesetError, fn ->
        %User{}
        |> User.changeset(attrs)
        |> Repo.insert!()
      end
    end
  end

  defp insert_user(attrs) do
    %User{}
    |> User.changeset(attrs)
    |> Repo.insert!()
  end
end
