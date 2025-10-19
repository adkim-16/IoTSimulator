defmodule AppBackend.Accounts do
  @moduledoc """
  The Accounts context for user authentication
  """

  import Ecto.Query, warn: false
  alias AppBackend.Repo
  alias AppBackend.Accounts.User

  @doc """
  Authenticates a user with username and password
  """
  def authenticate_user(username, password) do
    user = Repo.get_by(User, username: username)

    case user do
      nil ->
        # User not found
        {:error, :invalid_credentials}

      user ->
        # Check password (in production, use Argon2 or bcrypt)
        if user.password_hash == hash_password(password) do
          {:ok, user}
        else
          {:error, :invalid_credentials}
        end
    end
  end

  @doc """
  Gets a single user by ID
  """
  def get_user!(id), do: Repo.get!(User, id)

  @doc """
  Gets a single user by ID, returns {:ok, user} or {:error, :not_found}
  """
  def get_user(id) do
    case Repo.get(User, id) do
      nil -> {:error, :not_found}
      user -> {:ok, user}
    end
  end

  @doc """
  Gets a single user by username
  """
  def get_user_by_username(username), do: Repo.get_by(User, username: username)

  @doc """
  Creates a user with username and password
  """
  def create_user(attrs) do
    %User{}
    |> User.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Simple password hashing
  """
  def hash_password(password) do
    :crypto.hash(:sha256, password) |> Base.encode64()
  end
end
