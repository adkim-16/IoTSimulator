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

  pipeline :login_layout do
    plug :put_root_layout, html: {AppWeb.Layouts, :login}
  end

  pipeline :auth do
    plug AppWeb.AuthPlug
  end

  scope "/", AppWeb do
    pipe_through [:browser, :login_layout]

    get "/", PageController, :home
    get "/login", AuthController, :login
    post "/auth/authenticate", AuthController, :authenticate
    post "/logout", AuthController, :logout
    delete "/logout", AuthController, :logout
  end

  scope "/", AppWeb do
    pipe_through [:browser, :auth]

    live "/simulations", SimulationManagementLive
    live "/simulations/:sim/devices", DeviceControlLive
    live "/performance", PerformanceLive
  end
end
