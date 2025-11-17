alias AppBackend.Repo
alias AppBackend.Accounts.User
alias AppBackend.Devices.DeviceModel
alias AppBackend.Simulations.Simulation

# Delete existing data
Repo.delete_all(Simulation)
Repo.delete_all(DeviceModel)
Repo.delete_all(User)

# Create admin user
admin_user =
  Repo.insert!(%User{
    username: "admin",
    password_hash: :crypto.hash(:sha256, "123") |> Base.encode64()
  })

# Create device models (only if they don't exist)
hvac_model =
  case Repo.get_by(DeviceModel, model_key: "hvac_fan_001") do
    nil ->
      Repo.insert!(%DeviceModel{
        model_key: "hvac_fan_001",
        description: "HVAC Fan Controller",
        default_frequency: 30,
        default_fan_speed: 50,
        capabilities: %{
          "temperature_control" => true,
          "fan_speed_control" => true,
          "humidity_sensing" => true,
          "frequency_range" => %{"min" => 10, "max" => 60},
          "battery_range" => %{"min" => 1, "max" => 100},
          "unit" => "°C"
        }
      })

    existing ->
      existing
  end

air_sensor_model =
  case Repo.get_by(DeviceModel, model_key: "air_sensor_001") do
    nil ->
      Repo.insert!(%DeviceModel{
        model_key: "air_sensor_001",
        description: "Air Quality Sensor",
        default_frequency: 60,
        default_fan_speed: nil,
        capabilities: %{
          "co2_measurement" => true,
          "pm25_measurement" => true,
          "temperature_measurement" => true,
          "frequency_range" => %{"min" => 10, "max" => 60},
          "battery_range" => %{"min" => 1, "max" => 100},
          "unit" => "ppm"
        }
      })

    existing ->
      existing
  end

# Create a sample simulation
Repo.insert!(%Simulation{
  name: "Office Building HVAC Simulation",
  model_quantities: %{
    "hvac_fan_001" => 5,
    "air_sensor_001" => 10
  },
  config_json: %{
    "building_floors" => 3,
    "simulation_duration" => 3600
  }
})

IO.puts("✅ Database seeded successfully!")
IO.puts("👤 Admin user created: admin / 123")
IO.puts("🏢 Device models created/verified")
IO.puts("📊 Sample simulation created")
