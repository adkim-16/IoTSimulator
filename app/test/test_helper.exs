ExUnit.start()
Ecto.Adapters.SQL.Sandbox.mode(AppBackend.Repo, :auto)

# Configure ExUnit to skip tests tagged with :skip_mqtt
ExUnit.configure(exclude: [skip_mqtt: true])
