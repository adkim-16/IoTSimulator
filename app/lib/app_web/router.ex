defmodule AppWeb.Router do
  use AppWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {AppWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :auth do
    plug AppWeb.AuthPlug
  end

  scope "/", AppWeb do
    pipe_through :browser

    get "/", PageController, :home
    get "/login", AuthController, :login
    post "/auth/authenticate", AuthController, :authenticate #controller action that is called when user submits login form
    post "/logout", AuthController, :logout
    delete "/logout", AuthController, :logout
  end

  live_session :default, on_mount: [AppWeb.UserOnMount] do
    scope "/", AppWeb do
      pipe_through [:browser, :auth]

      live "/simulations", SimulationManagementLive
      live "/devices", DeviceControlLive
    end
  end
end
#eventually need to add a route for simulations/ id so that we can access the simulation by id and see its details even in stopped state
