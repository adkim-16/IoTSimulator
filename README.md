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

---

# Device Management System

## Overview

The device management system allows you to create simulations with specific device model types and quantities, then dynamically add/remove devices while simulations are running. This provides real-time control over IoT device populations.

## Device Model Types

The system supports two main device model types:

- **HVAC Fan Controller** (`hvac_fan_001`)
  - Temperature control, fan speed control, humidity sensing
  - Default frequency: 30 seconds
  - Default fan speed: 50%

- **Air Quality Sensor** (`air_sensor_001`) 
  - CO2 measurement, PM2.5 measurement, temperature measurement
  - Default frequency: 60 seconds
  - No fan speed (sensor only)

## Simulation Creation Process

### 1. Form-Based Device Configuration

**Location**: Simulation Management Page (`/simulations`)

**Updated Process**:
1. User enters simulation name
2. User configures device quantities for each model type:
   - HVAC Fans: [quantity input]
   - Air Quality Sensors: [quantity input]
3. Form submission creates simulation with `model_quantities` map

**Code Flow**:
```elixir
# Event: "create_simulation"
def handle_event("create_simulation", params, socket) do
  # Extract quantities for each device model
  model_quantities = %{
    "hvac_fan_001" => 5,    # User entered 5
    "air_sensor_001" => 3   # User entered 3
  }
  
  # Create simulation with device breakdown
  Simulations.create_simulation(%{
    name: "My Simulation",
    model_quantities: model_quantities
  })
end
```

### 2. Database Storage

**Schema**: `simulations` table
- `name`: Simulation name
- `model_quantities`: JSONB map of device model → quantity
- `config_json`: Additional simulation configuration

**Example**:
```json
{
  "model_quantities": {
    "hvac_fan_001": 5,
    "air_sensor_001": 3
  }
}
```

## Device Control Page

### 1. Real-Time Device Management

**Location**: `/simulations/{id}/devices`

**Features**:
- Live device telemetry display
- Actions dropdown with device management options
- Device selection for bulk operations

### 2. Actions Dropdown

**UI Component**:
```heex
<div class="dropdown">
  <button phx-click="toggle_actions_dropdown">Actions ▼</button>
  <div class="dropdown-content">
    <button phx-click="show_add_devices_modal">➕ Add Devices</button>
    <button phx-click="remove_selected_devices">🗑️ Remove Selected</button>
  </div>
</div>
```

**Event Handlers**:
```elixir
def handle_event("toggle_actions_dropdown", _params, socket) do
  # Toggle dropdown visibility
  {:noreply, assign(socket, show_actions_dropdown: !socket.assigns.show_actions_dropdown)}
end
```

### 3. Add Devices Modal

**Process**:
1. User clicks "Add Devices" → Modal opens
2. User enters quantities for each device model type
3. Form submission processes the request
4. Database updates with new device quantities
5. MQTT command sent to update simulation containers
6. UI updates in real-time

**Code Flow**:
```elixir
def handle_event("add_devices", params, socket) do
  # Extract quantities from form
  add_quantities = %{
    "hvac_fan_001" => 2,    # User wants to add 2 HVAC fans
    "air_sensor_001" => 1   # User wants to add 1 air sensor
  }
  
  # Get current simulation
  simulation = Simulations.get_simulation(simulation_id)
  
  # Calculate new totals
  new_model_quantities = %{
    "hvac_fan_001" => 5 + 2,  # 7 total
    "air_sensor_001" => 3 + 1 # 4 total
  }
  
  # Update database
  Simulations.update_simulation(simulation.id, %{
    model_quantities: new_model_quantities
  })
  
  # Send MQTT command
  MQTT.Publisher.set_device_count(simulation_id, 11) # 7 + 4 = 11
  
  # Broadcast update to other pages
  Phoenix.PubSub.broadcast(PubSub, "simulations", {:simulation_updated, updated_simulation})
end
```

### 4. Remove Devices

**Process**:
1. User selects devices using checkboxes in the table
2. User clicks "Remove Selected"
3. System calculates new device count
4. MQTT command sent to update simulation containers

**Code Flow**:
```elixir
def handle_event("remove_selected_devices", _params, socket) do
  # Get selected devices
  selected_devices = socket.assigns.device_value_list
  |> Enum.filter(fn device -> device["selected"] end)
  
  # Calculate new total count
  new_total_count = socket.assigns.device_count - length(selected_devices)
  
  # Send MQTT command
  MQTT.Publisher.set_device_count(simulation_id, new_total_count)
end
```

## Real-Time Updates

### 1. MQTT Communication

**Publisher** (`AppBackend.MQTT.Publisher`):
```elixir
def set_device_count(sim_id, count) do
  topic = "iot/control/config/#{sim_id}"
  payload = %{
    command: "set_device_count",
    count: count,
    timestamp: DateTime.utc_now()
  }
  |> Jason.encode!()
  
  Tortoise.publish("app_backend_publisher", topic, payload)
end
```

**Subscriber** (`AppBackend.MQTT.SubscriberHandler`):
```elixir
def handle_message(["iot", "status", "config", simulation_id], payload, state) do
  case Jason.decode(payload) do
    {:ok, %{"current_count" => count}} ->
      # Broadcast to LiveView
      Phoenix.PubSub.broadcast(PubSub, "device_updates:#{simulation_id}", {
        :device_count_updated, 
        simulation_id, 
        count
      })
  end
end
```

### 2. LiveView Updates

**Device Control Page**:
```elixir
def handle_info({:device_count_updated, sim_id, count}, socket) do
  if to_string(sim_id) == to_string(socket.assigns.simulation_id) do
    {:noreply, assign(socket, device_count: count)}
  end
end
```

**Simulation Management Page**:
```elixir
def handle_info({:simulation_updated, updated_simulation}, socket) do
  # Update simulations list with new device counts
  updated_simulations = socket.assigns.simulations
  |> Enum.map(fn sim ->
    if sim.id == updated_simulation.id, do: updated_simulation, else: sim
  end)
  
  {:noreply, assign(socket, simulations: updated_simulations)}
end
```

## Data Flow Summary

```
1. User Action (Add/Remove Devices)
   ↓
2. LiveView Event Handler
   ↓
3. Database Update (Simulations.update_simulation)
   ↓
4. MQTT Command (Publisher.set_device_count)
   ↓
5. IoT Simulator Container Updates
   ↓
6. MQTT Status Response
   ↓
7. PubSub Broadcast
   ↓
8. LiveView Updates (Real-time UI)
```

## Key Components

### Event Handlers
- `create_simulation` - Creates new simulation with device model breakdown
- `show_add_devices_modal` - Opens device addition modal
- `add_devices` - Processes device addition request
- `remove_selected_devices` - Removes selected devices
- `toggle_actions_dropdown` - Controls dropdown visibility

### Database Operations
- `Simulations.create_simulation/1` - Creates simulation with model quantities
- `Simulations.update_simulation/2` - Updates device quantities
- `Simulations.get_simulation/1` - Retrieves simulation data

### MQTT Operations
- `MQTT.Publisher.set_device_count/2` - Sends device count commands
- `MQTT.SubscriberHandler` - Processes status responses
- Topic: `iot/control/config/{simulation_id}` - Command channel
- Topic: `iot/status/config/{simulation_id}` - Status channel

### Real-Time Features
- LiveView WebSocket connections
- PubSub broadcasting between pages
- Automatic UI updates without page refresh
- Device selection and bulk operations




Adding and removing devices from sim 
- 
