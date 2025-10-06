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

<<<<<<< HEAD
  scope "/", AppWeb do
    pipe_through [:browser, :auth]

    live "/simulations", SimulationManagementLive
    live "/simulations/:sim/devices", DeviceControlLive
  end

  scope "/", AppWeb do
    pipe_through [:browser, :auth]

    post "/simulations/:sim_id/devices/set_count", DeviceController, :set_device_count
    get  "/simulations/:sim_id/devices/get_count", DeviceController, :get_device_count
    get  "/simulations/:sim_id/devices/status",    DeviceController, :get_device_status
=======
  live_session :default, on_mount: [AppWeb.UserOnMount] do
    scope "/", AppWeb do
      pipe_through [:browser, :auth]

      live "/simulations", SimulationManagementLive
      live "/devices", DeviceControlLive
    end
>>>>>>> 9660c1357cc68cfacf4a7e54cb3f504e6f116fe8
  end
end
