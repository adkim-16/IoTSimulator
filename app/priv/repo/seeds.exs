# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# Inside the script, you can read and write to any of your
# repositories directly:
#
#     AppBackend.Repo.insert!(%AppBackend.SomeSchema{})
#
# We recommend using the bang functions (`insert!`, `update!`
# and so on) as they will fail if something goes wrong.

alias AppBackend.Repo
alias AppBackend.Accounts.User
alias AppBackend.Devices.DeviceModel
alias AppBackend.Simulations.Simulation

# Delete existing user if it exists
Repo.delete_all(User)

# Create admin user with correct password hash
admin_user = Repo.insert!(%User{
  username: "asnarana",
  password_hash: :crypto.hash(:sha256, "123") |> Base.encode64()
})

# Create device models
hvac_model = Repo.insert!(%DeviceModel{
  model_key: "hvac_fan_001",
  description: "HVAC Fan Controller",
  default_frequency: 30,
  default_fan_speed: 50,
  capabilities: %{
    "temperature_control" => true,
    "fan_speed_control" => true,
    "humidity_sensing" => true
  }
})

air_sensor_model = Repo.insert!(%DeviceModel{
  model_key: "air_sensor_001",
  description: "Air Quality Sensor",
  default_frequency: 60,
  default_fan_speed: nil,
  capabilities: %{
    "co2_measurement" => true,
    "pm25_measurement" => true,
    "temperature_measurement" => true
  }
})

# Create a sample simulation
Repo.insert!(%Simulation{
  name: "Office Building HVAC Simulation",
  status: "stopped",
  created_by: admin_user.id,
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
IO.puts("👤 Admin user created: asnarana / 123")
IO.puts("🏢 Device models created: HVAC Fan, Air Sensor")
IO.puts("📊 Sample simulation created")
