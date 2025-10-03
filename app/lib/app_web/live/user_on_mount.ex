defmodule AppWeb.UserOnMount do
  @moduledoc """
  A LiveView `on_mount` hook that automatically assigns the current user
  to the socket for all LiveViews in a `live_session`.
  """

  import Phoenix.Component
  alias AppWeb.AuthPlug

  # Automatically called for each LiveView in the live_session
  def on_mount(:default, _params, session, socket) do
    current_user = AuthPlug.get_current_user(session)
    {:cont, assign(socket, :current_user, current_user)}
  end
end
