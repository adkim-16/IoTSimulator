# Fall 2025 Senior Design Team 13 - Mann-Hummel High Volume IoT Monitoring + Controls

This repo is a single Phoenix (LiveView) app plus supporting services to simulate a bunch of IoT devices. We merged the old separate frontend/backend into one app so LiveView can do its thing over WebSockets without extra steps.

## How to run (Docker)

1. Make sure Docker Desktop is running
2. Create a `.env` file in the root directory with MQTT settings:

   ```bash
   MQTT_HOST=mqtt-broker
   MQTT_PORT=1883
   ```

3. From the repo root, run:

   ```bash
   docker compose up --build
   ```

4. Open the app at:
   - http://localhost:4000
   - Device dashboard: http://localhost:4000/devices

If it’s your first time, the build will take a minute (it pulls deps, compiles, etc). After it’s up, it auto-reloads when you rebuild the container.

## What’s running

- Phoenix app (LiveView) – the web UI and MQTT client live together here
- Postgres – included for future persistence (not really used yet)
- MQTT broker (Eclipse Mosquitto) – message bus for device control/status
- IoT simulator – fakes devices and talks over MQTT

## How the UI + LiveView + MQTT fit together (quick version)

- The page at `/devices` is a LiveView. That means the HTML updates over a WebSocket automatically.
- When you click “Update Devices”, we publish an MQTT message like `{command: "set_device_count", count: N}` to the control topic.
- The simulator listens to that topic, changes its internal device count, and then publishes status back (like current count or a list of devices).
- Our Phoenix app is also subscribed to the status topic. When messages come in, we broadcast via PubSub and the LiveView updates right away, so you see the latest count/status without refreshing.

Buttons you’ll see:

- Update Devices – sends the new count to the simulator over MQTT
- Refresh Status – asks the simulator to send the latest status right now

## Notes / Tips

- If buttons don’t seem to do anything, open the browser console and ensure LiveView JS loaded (you should see a log that it’s connected). Also make sure the MQTT containers are up in Docker.
- To rebuild after code changes in the Phoenix app, re-run:

  ```bash
  docker compose up --build
  ```

- App code lives in `app/`. The LiveView for devices is under `app/lib/app_web/live/`.

That’s it. It’s a simple loop: UI -> MQTT command -> simulator -> MQTT status -> UI updates.

## Quick Start - First Time Setup

### 1. Start all services in detached mode
```bash
docker compose up --build -d
```

### 2. Wait 30-60 seconds for containers to initialize, then run migrations
```bash
docker exec -it phoenix-unified-app mix ecto.migrate
```

### 3. Seed the database with default data
```bash
docker exec -it phoenix-unified-app mix run priv/repo/seeds.exs
```

### 4. Access the application
- Go to http://localhost:4000
- Login with `admin` / `123`
- You'll be redirected to the simulation management page

---

## Using the Application

### Create Simulations
- Click "Create New Simulation"
- Enter a name and device count
- Click "Create Simulation"
- Simulation is saved but not running

### Start a Simulation
- Click "Start" on any simulation
- You'll be automatically redirected to the live telemetry page
- Watch real-time device data streaming

### Manage Simulations
- Go back to simulations page
- Stop running simulations
- Delete simulations you don't need

---

## Troubleshooting

### If you see "Phoenix.Ecto.PendingMigrationError":
```bash
docker exec -it phoenix-unified-app mix ecto.migrate
```

### If migrations fail or you want to start fresh:
```bash
# Stop all containers and remove volumes
docker compose down -v

# Start fresh
docker compose up --build -d

# Run migrations
docker exec -it phoenix-unified-app mix ecto.migrate

# Seed the database
docker exec -it phoenix-unified-app mix run priv/repo/seeds.exs
```

---

## Advanced Database Commands

### Access PostgreSQL directly
```bash
docker exec -it 2025fall-team13-mann-hummel-postgres-1 psql -U postgres -d my_app_dev
```

### Create a new migration
```bash
docker exec -it phoenix-unified-app mix ecto.gen.migration your_migration_name
```

### View migration status
```bash
docker exec -it phoenix-unified-app mix ecto.migrations
```

### Reset database (WARNING: deletes all data)
```bash
# Stop all containers first
docker compose down

# Start fresh
docker compose up -d

# Reset the database
docker exec -it phoenix-unified-app mix ecto.reset
```

---


# A. User Authenthication system
 app/lib/app_backend/accounts.ex
 app/lib/app_backend/accounts/user.ex
 app/lib/app_web/controllers/auth_controller.ex
 app/lib/app_web/plugs/auth_plug.ex

Users stored in users table with hashed passwords
Session-based authentication using signed cookies
AuthPlug protects routes requiring login
CSRF tokens protect all forms and AJAX requests

Login → Validate credentials → Store user_id in session → Redirect to /simulations

# B. Simulation Management System

 app/lib/app_backend/simulations.ex
 app/lib/app_backend/simulations/simulation.ex
 app/lib/app_web/live/simulation_management_live.ex

simulations:
- id (primary key)
- name (string)
- created_by (foreign key to users.id)
- model_quantities (jsonb) - e.g. %{"default" => 50}
- config_json (jsonb)
- created_at(time)
- updated_at (timestamp)  ( tech no part of db)


Key Features:
Create simulations: Saved to database (not running)
Start/Stop simulations: Memory-based state tracking
Delete simulations: Remove from database
List all simulations: User-specific with status

# right now, I seed database with real life example of the hvac fans ,for right now I just keep field called default for testing purposes. Someone else can later implement that. 

# C. Running state managment
 app/lib/app_backend/running_simulations.ex

 how it works:
GenServer with ETS (Erlang Term Storage) table 
Tracks {user_id, simulation_id} mappings
Only one simulation per user can be running - right now --> we can later fix 
In-memory state (not persisted to database) 


 # Memory (RunningSimulations): 
  GenServer maintains the ETS table state
 If it crashes, supervisor restarts it
 State is managed in a controlled way
  GenServer ensures thread-safe access to the ETS table

- Stores ONLY the currently running simulation
 - Temporary state
 - user_id -> simulation_id mapping



# D. Real-time Telemetry Display
 app/lib/app_web/live/device_control_live.ex

Features:
Shows currently running simulation
Real-time device status updates via Phoenix PubSub
MQTT integration for live data streaming
Clean telemetry display (no simulation controls)

User Login → AuthController → Validate credentials → Store session → Redirect to /simulation
Create Form → SimulationManagementLive → Simulations.create_simulation() → Database insert → UI update(ETS)
Start Button → RunningSimulations.set_running() → MQTT command → IoT Simulator → Device spawning → Redirect to /devices
IoT Devices → MQTT publish → Phoenix MQTTSubscriber → PubSub broadcast → DeviceControlLive → Real-time UI update
Stop Button → RunningSimulations.stop_running() → MQTT stop command → IoT Simulator → Device cleanup → UI update

** Right now its implementted such that there is ONE simulation running at one time.
The system uses an in-memory ETS table to track running simulations:

 ETS table stores: {user_id, simulation_id} 
  Example: {1, 14} means user 123 has simulation 456 running

Thought that is a good starting point. We can then implement multiple simulations. ETS is good with this becuase we can support more entries ( meaning more users ) and within each entry, we can extend the type of ets entry from set to list such that the value is now list of ids ( meaning multiple running simulations at one time for a user) .But at least right now, we have start, stop , login and, create, remove implemented 



when starting a sim 
- RunningSimulations.set_running_simulation(user_id, simulation_id)
- AppBackend.MQTTPublisher.set_device_count(device_count)
-  UI automatically updates to show "running" status

when stopping sim 
- RunningSimulations.stop_running_simulation(user_id)
- AppBackend.MQTTPublisher.set_device_count(0)
- right now the UI is bugging with stop ( like you will Stop it but you will not see option to start)
- you have to reload page to see that change( requires more work)






