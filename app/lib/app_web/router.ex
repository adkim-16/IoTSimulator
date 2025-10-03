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
    # controller action that is called when user submits login form
    post "/auth/authenticate", AuthController, :authenticate
    post "/logout", AuthController, :logout
    delete "/logout", AuthController, :logout
  end

  scope "/", AppWeb do
    pipe_through [:browser, :auth]

    live "/simulations", SimulationManagementLive
    live "/simulations/:sim/devices", DeviceControlLive
  end

  scope "/", AppWeb do
    pipe_through [:browser, :auth]

    # Example REST API routes for device control
    post "/simulations/:sim_id/devices/set_count", DeviceController, :set_device_count
    get  "/simulations/:sim_id/devices/get_count", DeviceController, :get_device_count
    get  "/simulations/:sim_id/devices/status",    DeviceController, :get_device_status
  end
end
