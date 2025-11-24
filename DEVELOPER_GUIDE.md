# Developer's Guide

This guide is for anyone who wants to work on this codebase - whether you're a sponsor looking to extend functionality, a future senior design team taking over the project, or a developer integrating it with other systems. We've tried to document the stuff that took us way too long to figure out the first time.

## Table of Contents

1. [Quick Start](#quick-start)
2. [Development Environment Setup](#development-environment-setup)
3. [Project Structure](#project-structure)
4. [Common Development Tasks](#common-development-tasks)
5. [Extending the System](#extending-the-system)
6. [Building the Application](#building-the-application)
7. [Testing](#testing)
8. [Troubleshooting](#troubleshooting)

---

## Quick Start

If you just want to get it running and start coding:

```bash
# Clone the repo
git clone <repo-url>
cd 2025Fall-Team13-Mann-Hummel

# Start everything with Docker (easiest)
docker compose up --build -d

# Wait a bit, then run migrations
docker exec -it phoenix-unified-app mix ecto.migrate
docker exec -it phoenix-unified-app mix run priv/repo/seeds.exs

# Access at http://localhost:4000
# Login: admin / 123
```

That's it. If you want to understand what's happening or work locally without Docker, keep reading.

---

## Development Environment Setup

### What You Need

This is a Phoenix (Elixir) application, so you'll need:
- Elixir 1.15+ and Erlang/OTP
- PostgreSQL 14+
- Node.js 18+ (for building assets)
- Docker (optional, but recommended for MQTT broker)

### Installation by Operating System

#### macOS

**Using Homebrew (recommended):**

```bash
# Install Homebrew if you don't have it
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Install Elixir and Erlang
brew install elixir

# Install PostgreSQL
brew install postgresql@14
brew services start postgresql@14

# Install Node.js
brew install node

# Verify installations
elixir --version  # Should show 1.15+
node --version    # Should show 18+
psql --version    # Should show 14+
```

**Manual Installation:**

If Homebrew isn't your thing:
1. Download Elixir from https://elixir-lang.org/install.html
2. Download PostgreSQL from https://www.postgresql.org/download/macosx/
3. Download Node.js from https://nodejs.org/

#### Linux (Ubuntu/Debian)

```bash
# Update package list
sudo apt-get update

# Install Erlang and Elixir
sudo apt-get install -y erlang elixir

# Install PostgreSQL
sudo apt-get install -y postgresql-14 postgresql-contrib
sudo systemctl start postgresql
sudo systemctl enable postgresql

# Install Node.js (using NodeSource repository)
curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
sudo apt-get install -y nodejs

# Create PostgreSQL user and database
sudo -u postgres createuser -s $USER
sudo -u postgres createdb my_app_dev

# Verify
elixir --version
node --version
psql --version
```

#### Linux (Fedora/RHEL)

```bash
# Install Erlang and Elixir
sudo dnf install -y erlang elixir

# Install PostgreSQL
sudo dnf install -y postgresql-server postgresql
sudo postgresql-setup --initdb
sudo systemctl start postgresql
sudo systemctl enable postgresql

# Install Node.js
sudo dnf install -y nodejs npm

# Create PostgreSQL user
sudo -u postgres createuser -s $USER
sudo -u postgres createdb my_app_dev
```

#### Windows

**Option 1: Using WSL2 (Recommended)**

```powershell
# Install WSL2 if you haven't
wsl --install

# Then follow the Linux (Ubuntu) instructions above inside WSL
```

**Option 2: Native Windows**

1. Install Elixir: Download installer from https://elixir-lang.org/install.html#windows
2. Install PostgreSQL: Download from https://www.postgresql.org/download/windows/
3. Install Node.js: Download from https://nodejs.org/
4. Add all to your PATH

**Note:** We've had mixed results with native Windows. WSL2 is much more reliable.

### Setting Up the Project

Once you have the dependencies installed:

```bash
# Clone the repository
git clone <repository-url>
cd 2025Fall-Team13-Mann-Hummel/app

# Install Elixir dependencies
mix deps.get

# Install asset build tools (Tailwind, esbuild)
mix assets.setup

# Configure database (edit config/dev.exs if needed)
# Default assumes PostgreSQL running locally with your username

# Create and migrate database
mix ecto.create
mix ecto.migrate

# Seed initial data (creates admin user, device models, sample simulation)
mix run priv/repo/seeds.exs

# Build assets
mix assets.build

# Start the server
mix phx.server
```

The app should now be running at http://localhost:4000. Login with `admin` / `123`.

### Setting Up MQTT Broker

The app needs an MQTT broker. Easiest way is Docker:

```bash
# From project root
docker compose up -d mqtt-broker
```

Or install Mosquitto locally:
- macOS: `brew install mosquitto`
- Linux: `sudo apt-get install mosquitto mosquitto-clients`
- Windows: Download from https://mosquitto.org/download/

Then update `config/dev.exs`:
```elixir
config :app_backend, :mqtt_host, "localhost"
config :app_backend, :mqtt_port, 1883
```

---

## Project Structure

Here's where everything lives. We organized it to make sense, but it might not be obvious at first.

```
2025Fall-Team13-Mann-Hummel/
├── app/                          # Main Phoenix application
│   ├── lib/
│   │   ├── app_backend/          # Business logic (the "backend")
│   │   │   ├── accounts/        # User authentication
│   │   │   │   ├── accounts.ex  # Context module (CRUD operations)
│   │   │   │   └── user.ex      # Ecto schema
│   │   │   ├── devices/         # Device model definitions
│   │   │   │   ├── devices.ex   # Context module
│   │   │   │   └── device_model.ex  # Schema for device types
│   │   │   ├── simulations/     # Simulation management
│   │   │   │   ├── simulations.ex      # Context (database operations)
│   │   │   │   ├── simulation.ex       # Schema
│   │   │   │   ├── simulation_state.ex # GenServer (in-memory state)
│   │   │   │   ├── simulation_manager.ex  # Orchestrates sim lifecycle
│   │   │   │   └── simulation_supervisor.ex  # Supervises sim processes
│   │   │   ├── mqtt/            # MQTT client code
│   │   │   │   ├── publisher.ex        # Sends commands to IoT simulators
│   │   │   │   ├── subscriber.ex      # Receives status from simulators
│   │   │   │   ├── subscriber_handler.ex  # Processes incoming messages
│   │   │   │   ├── topic_manager.ex    # Topic name helpers
│   │   │   │   └── client_supervisor.ex  # Manages MQTT connections
│   │   │   ├── repo.ex          # Ecto repository
│   │   │   ├── application.ex   # OTP application (starts everything)
│   │   │   └── system_metrics.ex  # CPU/RAM monitoring
│   │   │
│   │   └── app_web/             # Web layer (controllers, LiveViews)
│   │       ├── controllers/     # Traditional MVC controllers
│   │       │   ├── auth_controller.ex  # Login/logout
│   │       │   └── page_controller.ex  # Home page
│   │       ├── live/           # Phoenix LiveView pages
│   │       │   ├── simulation_management_live/  # Simulation list page
│   │       │   ├── device_control_live/          # Device telemetry page
│   │       │   └── performance_live.ex          # Performance dashboard
│   │       ├── components/      # Reusable UI components
│   │       ├── plugs/          # HTTP middleware
│   │       │   └── auth_plug.ex  # Requires authentication
│   │       └── router.ex       # URL routing
│   │
│   ├── priv/
│   │   └── repo/
│   │       ├── migrations/     # Database migrations
│   │       └── seeds.exs      # Initial data
│   │
│   ├── assets/                  # Frontend assets
│   │   ├── css/                 # Stylesheets
│   │   ├── js/                  # JavaScript
│   │   └── tailwind.config.js   # Tailwind CSS config
│   │
│   ├── config/                  # Configuration files
│   │   ├── config.exs          # Shared config
│   │   ├── dev.exs             # Development config
│   │   ├── test.exs            # Test config
│   │   ├── prod.exs            # Production config
│   │   └── runtime.exs         # Runtime config (env vars)
│   │
│   └── test/                    # Tests
│
├── iot_simulator/               # Separate app that simulates IoT devices
│   └── lib/iot_simulator/
│       ├── device.ex            # Individual device GenServer
│       ├── device_manager.ex    # Manages all devices
│       └── models/              # Device model configs
│
└── mqtt-broker/                 # MQTT broker config (Docker)
```

### Key Files to Know About

**Starting Points:**
- `app/lib/app_backend/application.ex` - This is where the app starts. All supervisors are registered here.
- `app/lib/app_web/router.ex` - All routes are defined here. This is your map of the application.
- `app/config/dev.exs` - Development configuration. Database connection, MQTT settings, etc.

**Business Logic:**
- `app/lib/app_backend/simulations/simulations.ex` - Database operations for simulations
- `app/lib/app_backend/simulations/simulation_state.ex` - In-memory state for running simulations
- `app/lib/app_backend/mqtt/publisher.ex` - How we send commands to IoT simulators
- `app/lib/app_backend/mqtt/subscriber.ex` - How we receive status updates

**Web Layer:**
- `app/lib/app_web/live/simulation_management_live/` - The simulations list page
- `app/lib/app_web/live/device_control_live/` - The device telemetry page
- `app/lib/app_web/plugs/auth_plug.ex` - Authentication middleware

**Database:**
- `app/priv/repo/migrations/` - All database schema changes
- `app/priv/repo/seeds.exs` - Initial data (admin user, device models)

---

## Common Development Tasks

### Adding a New Database Table

Let's say you want to add a "notifications" table to track user notifications.

**1. Generate the migration:**

```bash
cd app
mix ecto.gen.migration create_notifications
```

This creates a file in `priv/repo/migrations/` with a timestamp prefix.

**2. Write the migration:**

Edit the migration file:

```elixir
defmodule AppBackend.Repo.Migrations.CreateNotifications do
  use Ecto.Migration

  def change do
    create table(:notifications) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :message, :text, null: false
      add :read, :boolean, default: false, null: false
      add :type, :string, null: false

      timestamps()
    end

    create index(:notifications, [:user_id])
    create index(:notifications, [:read])
  end
end
```

**3. Create the schema:**

Create `app/lib/app_backend/notifications/notification.ex`:

```elixir
defmodule AppBackend.Notifications.Notification do
  use Ecto.Schema
  import Ecto.Changeset

  schema "notifications" do
    field :message, :string
    field :read, :boolean, default: false
    field :type, :string
    belongs_to :user, AppBackend.Accounts.User

    timestamps()
  end

  def changeset(notification, attrs) do
    notification
    |> cast(attrs, [:message, :read, :type, :user_id])
    |> validate_required([:message, :type, :user_id])
  end
end
```

**4. Create the context module:**

Create `app/lib/app_backend/notifications/notifications.ex`:

```elixir
defmodule AppBackend.Notifications do
  import Ecto.Query
  alias AppBackend.Repo
  alias AppBackend.Notifications.Notification

  def create_notification(attrs) do
    %Notification{}
    |> Notification.changeset(attrs)
    |> Repo.insert()
  end

  def list_user_notifications(user_id) do
    from(n in Notification,
      where: n.user_id == ^user_id,
      order_by: [desc: n.inserted_at]
    )
    |> Repo.all()
  end

  def mark_as_read(notification_id) do
    Repo.get!(Notification, notification_id)
    |> Notification.changeset(%{read: true})
    |> Repo.update()
  end
end
```

**5. Run the migration:**

```bash
mix ecto.migrate
```

That's it. Now you can use `AppBackend.Notifications.create_notification/1` in your code.

### Adding a New LiveView Page

Want to add a notifications page? Here's how:

**1. Create the LiveView module:**

Create `app/lib/app_web/live/notifications_live.ex`:

```elixir
defmodule AppWeb.NotificationsLive do
  use AppWeb, :live_view

  alias AppBackend.Notifications
  alias AppBackend.Accounts

  @impl true
  def mount(_params, %{"user_id" => user_id}, socket) do
    notifications = Notifications.list_user_notifications(user_id)
    
    {:ok, 
     socket
     |> assign(:notifications, notifications)
     |> assign(:user_id, user_id)}
  end

  @impl true
  def handle_event("mark_read", %{"id" => id}, socket) do
    case Notifications.mark_as_read(id) do
      {:ok, _notification} ->
        # Refresh the list
        notifications = Notifications.list_user_notifications(socket.assigns.user_id)
        {:noreply, assign(socket, :notifications, notifications)}
      
      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to mark as read")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={:user}>
      <div class="container mx-auto p-4">
        <h1 class="text-2xl font-bold mb-4">Notifications</h1>
        
        <div class="space-y-2">
          <%= for notification <- @notifications do %>
            <div class={"p-4 border rounded #{if notification.read, do: "bg-gray-50", else: "bg-blue-50"}"}>
              <p><%= notification.message %></p>
              <button 
                phx-click="mark_read" 
                phx-value-id={notification.id}
                class="text-sm text-blue-600">
                Mark as read
              </button>
            </div>
          <% end %>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
```

**2. Add the route:**

Edit `app/lib/app_web/router.ex`:

```elixir
scope "/", AppWeb do
  pipe_through [:browser, :auth]

  live "/simulations", SimulationManagementLive
  live "/simulations/:sim/devices", DeviceControlLive
  live "/performance", PerformanceLive
  live "/notifications", NotificationsLive  # Add this line
end
```

**3. Access it:**

Navigate to http://localhost:4000/notifications (after logging in).

### Adding a New Device Model Type

The system supports different device types (like HVAC fans, air quality sensors). To add a new type:

**1. Add to database seed:**

Edit `app/priv/repo/seeds.exs`:

```elixir
# Add after existing device models
Repo.insert!(%DeviceModel{
  model_key: "motion_sensor_001",
  description: "Motion Detection Sensor",
  default_frequency: 15,
  default_fan_speed: nil,
  capabilities: %{
    "motion_detection" => true,
    "temperature_measurement" => true,
    "frequency_range" => %{"min" => 5, "max" => 30},
    "battery_range" => %{"min" => 1, "max" => 100},
    "unit" => "detections/min"
  }
})
```

**2. Add model configuration for simulator:**

Edit `iot_simulator/lib/iot_simulator/models/model_configs.ex`:

```elixir
@profiles %{
  # ... existing profiles ...
  "motion_sensor_001" => %{
    amplitude: 5,
    frequency: 0.2,
    offset: 0,
    noise_amplitude: 1.0,
    decimals: 0,
    unit: "detections/min"
  }
}
```

**3. Update UI forms:**

In `app/lib/app_web/live/simulation_management_live/components/add_simulation_modal.ex`, add the new device type to the form.

That's it. The new device type will now appear in simulation creation forms and the simulator will know how to generate data for it.

### Adding a New MQTT Topic

The app communicates with IoT simulators via MQTT. Topics follow the pattern `iot/{category}/{action}/{simulation_id}`.

**1. Define the topic:**

Edit `app/lib/app_backend/mqtt/topic_manager.ex`:

```elixir
defmodule AppBackend.MQTT.TopicManager do
  # ... existing topics ...
  
  def device_config_topic(sim_id), do: "iot/control/config/#{sim_id}"
  def device_status_topic(sim_id), do: "iot/status/config/#{sim_id}"
  
  # Add your new topic
  def alerts_topic(sim_id), do: "iot/alerts/#{sim_id}"
end
```

**2. Subscribe to it:**

Edit `app/lib/app_backend/mqtt/subscriber.ex`:

```elixir
def init(_) do
  # ... existing subscriptions ...
  
  {:ok, _} = Tortoise.Supervisor.start_child(
    name: :alerts_subscriber,
    handler: {AppBackend.MQTT.SubscriberHandler, []},
    server: {Tortoise.Transport.Tcp, host: mqtt_host(), port: mqtt_port()},
    subscriptions: [
      {TopicManager.alerts_topic("+"), qos: 1}
    ]
  )
end
```

**3. Handle messages:**

Edit `app/lib/app_backend/mqtt/subscriber_handler.ex`:

```elixir
def handle_message(["iot", "alerts", sim_id], payload, state) do
  case Jason.decode(payload) do
    {:ok, alert_data} ->
      # Process the alert
      # Maybe broadcast via PubSub to update LiveView
      Phoenix.PubSub.broadcast(
        AppBackend.PubSub,
        "alerts:#{sim_id}",
        {:new_alert, alert_data}
      )
      {:ok, state}
    
    {:error, _} ->
      {:ok, state}
  end
end
```

**4. Listen in LiveView:**

In your LiveView module:

```elixir
def mount(_params, _session, socket) do
  if connected?(socket) do
    Phoenix.PubSub.subscribe(AppBackend.PubSub, "alerts:#{simulation_id}")
  end
  {:ok, socket}
end

def handle_info({:new_alert, alert_data}, socket) do
  # Update socket with new alert
  {:noreply, assign(socket, :alerts, [alert_data | socket.assigns.alerts])}
end
```

### Modifying the Database Schema

Need to add a column to an existing table?

**1. Generate migration:**

```bash
mix ecto.gen.migration add_status_to_simulations
```

**2. Write migration:**

```elixir
defmodule AppBackend.Repo.Migrations.AddStatusToSimulations do
  use Ecto.Migration

  def change do
    alter table(:simulations) do
      add :status, :string, default: "draft"
    end
    
    create index(:simulations, [:status])
  end
end
```

**3. Update schema:**

Edit `app/lib/app_backend/simulations/simulation.ex`:

```elixir
schema "simulations" do
  field :name, :string
  field :status, :string, default: "draft"  # Add this
  # ... other fields
end

def changeset(simulation, attrs) do
  simulation
  |> cast(attrs, [:name, :status, ...])  # Add :status
  |> validate_required([:name])
end
```

**4. Run migration:**

```bash
mix ecto.migrate
```

---

## Extending the System

### Extension Points

We designed a few places where you can easily add functionality without touching core code.

#### 1. Device Model System

The device model system is extensible. Each device type has:
- A database record in `device_models` table
- A configuration in `iot_simulator/lib/iot_simulator/models/model_configs.ex`
- UI representation in simulation forms

**To add a completely new device category:**

1. Add the device model to the database (via seeds or migration)
2. Add the model config with data generation parameters
3. Update the UI forms to include it
4. The simulator will automatically generate appropriate data

The simulator uses the model config to generate realistic sensor data. The `amplitude`, `frequency`, `offset`, and `noise_amplitude` parameters control the waveform.

#### 2. MQTT Message Processing

The MQTT subscriber handler (`app/lib/app_backend/mqtt/subscriber_handler.ex`) processes all incoming messages. You can add new message types by adding pattern matches:

```elixir
def handle_message(["iot", "your_category", "your_action", sim_id], payload, state) do
  # Your processing logic
  {:ok, state}
end
```

Messages are automatically routed based on the topic structure.

#### 3. Simulation State Management

The `SimulationState` GenServer (`app/lib/app_backend/simulations/simulation_state.ex`) tracks running simulations. You can extend it to track additional metrics:

```elixir
def handle_info({:custom_metric, data}, state) do
  updated_metrics = Map.put(state.custom_metrics, :new_metric, data)
  updated_state = %{state | custom_metrics: updated_metrics}
  
  # Broadcast to LiveViews
  Phoenix.PubSub.broadcast(AppBackend.PubSub, "simulation:#{state.simulation_id}", 
    {:metric_updated, :new_metric, data})
  
  {:noreply, updated_state}
end
```

#### 4. Authentication System

Currently uses simple username/password. To add OAuth or other providers:

1. Add the OAuth library to `mix.exs`
2. Create a new controller action in `app/lib/app_web/controllers/auth_controller.ex`
3. Add route in `router.ex`
4. Update `AuthPlug` if needed to handle OAuth tokens

The `Accounts` context (`app/lib/app_backend/accounts/accounts.ex`) handles all user operations, so you can add OAuth user creation there.

#### 5. Performance Metrics

The `SystemMetrics` module (`app/lib/app_backend/system_metrics.ex`) reads CPU and RAM. To add more metrics:

```elixir
defmodule AppBackend.SystemMetrics do
  # ... existing code ...
  
  def get_disk_usage do
    # Your implementation
    # Read from /proc/diskstats or use System.cmd
  end
  
  def get_network_stats do
    # Your implementation
  end
end
```

Then update `PerformanceLive` to display them.

### Example: Adding Email Notifications

Here's a complete example of adding email notifications when a simulation completes.

**1. Add Swoosh (email library) - already in deps, but configure it:**

Edit `app/config/dev.exs`:

```elixir
config :app_backend, AppBackend.Mailer,
  adapter: Swoosh.Adapters.Local  # For dev, use Local
```

**2. Create mailer module:**

Create `app/lib/app_backend/notifications/email_notifier.ex`:

```elixir
defmodule AppBackend.Notifications.EmailNotifier do
  use Swoosh.Mailer, otp_app: :app_backend
  
  alias AppBackend.Accounts
  
  def simulation_complete(user_id, simulation_name) do
    user = Accounts.get_user!(user_id)
    
    new()
    |> to({user.username, user.email})
    |> from({"IoT Simulator", "noreply@example.com"})
    |> subject("Simulation Complete: #{simulation_name}")
    |> html_body("""
    <h1>Simulation Complete</h1>
    <p>Your simulation "#{simulation_name}" has finished running.</p>
    """)
    |> text_body("""
    Simulation Complete
    
    Your simulation "#{simulation_name}" has finished running.
    """)
    |> deliver()
  end
end
```

**3. Call it when simulation stops:**

Edit `app/lib/app_backend/simulations/simulation_manager.ex`:

```elixir
def stop_simulation(user_id, simulation_id) do
  # ... existing stop logic ...
  
  # Send email notification
  simulation = Simulations.get_simulation!(simulation_id)
  user = Accounts.get_user!(user_id)
  AppBackend.Notifications.EmailNotifier.simulation_complete(user.id, simulation.name)
  
  # ... rest of function ...
end
```

That's it. Now emails will be sent (to local mailbox in dev, real emails in prod with proper config).

---

## Building the Application

### Development Build

For local development, assets are built automatically when you run `mix phx.server`. But if you need to rebuild:

```bash
cd app
mix assets.build
```

This compiles:
- JavaScript (via esbuild)
- CSS (via Tailwind)

### Production Build

For production deployment:

```bash
cd app

# Set production environment
export MIX_ENV=prod

# Get only production dependencies
mix deps.get --only prod

# Compile
mix compile

# Build and minify assets
mix assets.deploy

# Create release (optional, for standalone deployment)
mix release
```

The `assets.deploy` command:
1. Minifies CSS with Tailwind
2. Bundles and minifies JavaScript with esbuild
3. Generates asset digests (for cache busting)

### Docker Build

The Dockerfile handles the build process:

```bash
# From project root
docker compose build phoenix-app
```

The Dockerfile:
1. Installs dependencies
2. Compiles the application
3. Builds assets
4. Sets up entrypoint script

You can also build manually:

```bash
cd app
docker build -t phoenix-app .
```

### Build Script

We have a simple build script you can use. Create `build.sh`:

```bash
#!/bin/bash
set -e

echo "Building application..."

cd app

# Check if we're in production mode
if [ "$MIX_ENV" != "prod" ]; then
    echo "Building for development..."
    mix deps.get
    mix assets.build
else
    echo "Building for production..."
    mix deps.get --only prod
    mix compile
    mix assets.deploy
fi

echo "Build complete!"
```

Make it executable: `chmod +x build.sh`

---

## Testing

### Running Tests

```bash
cd app

# Run all tests
mix test

# Run specific test file
mix test test/app_backend/simulations_test.exs

# Run tests in a specific directory
mix test test/app_backend/

# Run with coverage
mix test --cover

# Run only failed tests (useful when debugging)
mix test --failed

# Run tests in watch mode (requires file watcher)
mix test.watch
```

### Test Structure

Tests mirror the `lib/` structure:
- `test/app_backend/` - Tests for business logic
- `test/app_web/` - Tests for web layer (controllers, LiveViews)
- `test/support/` - Test helpers and fixtures

### Writing Tests

**Example: Testing a context function**

Create `test/app_backend/notifications_test.exs`:

```elixir
defmodule AppBackend.NotificationsTest do
  use AppBackend.DataCase
  
  alias AppBackend.Notifications
  
  describe "create_notification/1" do
    test "creates notification with valid data" do
      user = insert(:user)  # Assuming you have a factory
      
      attrs = %{
        user_id: user.id,
        message: "Test notification",
        type: "info"
      }
      
      assert {:ok, notification} = Notifications.create_notification(attrs)
      assert notification.message == "Test notification"
      assert notification.read == false
    end
    
    test "requires message and type" do
      assert {:error, changeset} = Notifications.create_notification(%{})
      assert "can't be blank" in errors_on(changeset).message
    end
  end
end
```

**Example: Testing a LiveView**

Create `test/app_web/live/notifications_live_test.exs`:

```elixir
defmodule AppWeb.NotificationsLiveTest do
  use AppWeb.ConnCase
  
  import Phoenix.LiveViewTest
  
  test "displays user notifications", %{conn: conn} do
    user = insert(:user)
    notification = insert(:notification, user: user)
    
    conn = log_in_user(conn, user)
    
    {:ok, view, _html} = live(conn, "/notifications")
    
    assert has_element?(view, "#notification-#{notification.id}")
    assert render(view) =~ notification.message
  end
  
  test "marks notification as read", %{conn: conn} do
    user = insert(:user)
    notification = insert(:notification, user: user, read: false)
    
    conn = log_in_user(conn, user)
    {:ok, view, _html} = live(conn, "/notifications")
    
    view
    |> element("button[phx-click='mark_read'][phx-value-id=#{notification.id}]")
    |> render_click()
    
    assert Repo.get!(Notification, notification.id).read == true
  end
end
```

### Test Database

Tests use a separate database (`my_app_test`). It's automatically created and migrated when you run tests. Each test runs in a transaction that's rolled back, so tests don't affect each other.

### Pre-commit Checks

We have a `precommit` alias that runs before committing:

```bash
mix precommit
```

This runs:
- Compilation with warnings as errors
- Code formatting check (`mix format --check-formatted`)
- All tests
- Dependency cleanup check

Set it up as a git hook:

```bash
# Create .git/hooks/pre-commit
cat > .git/hooks/pre-commit << 'EOF'
#!/bin/bash
cd app
mix precommit
EOF

chmod +x .git/hooks/pre-commit
```

---

## Troubleshooting

### Database Issues

**"relation does not exist" errors:**
```bash
# Make sure migrations are run
mix ecto.migrate

# If that doesn't work, reset the database
mix ecto.reset
```

**Connection refused:**
- Check PostgreSQL is running: `pg_isready` or `sudo systemctl status postgresql`
- Verify database name in `config/dev.exs` matches what you created
- Check PostgreSQL is listening: `sudo netstat -tulpn | grep 5432`

### MQTT Issues

**Can't connect to MQTT broker:**
- Check broker is running: `docker ps | grep mqtt` or `mosquitto -v`
- Verify host/port in config: `config/dev.exs` should have correct `mqtt_host` and `mqtt_port`
- Test connection: `mosquitto_pub -h localhost -t test -m "hello"`

**Messages not being received:**
- Check topic names match exactly (case-sensitive)
- Verify QoS levels match (we use QoS 1)
- Check subscriber is actually subscribed: Look for subscription confirmations in logs

### Asset Build Issues

**CSS/JS not updating:**
```bash
# Rebuild assets
mix assets.build

# Clear Phoenix digest cache
rm -rf priv/static/assets/.cache
mix phx.digest.clean --all
```

**Tailwind not working:**
- Make sure `mix assets.setup` was run
- Check `assets/tailwind.config.js` exists
- Verify Tailwind is in dependencies: `mix deps | grep tailwind`

### LiveView Issues

**WebSocket connection failing:**
- Check browser console for errors
- Verify `PHX_HOST` is set correctly in config (should match your domain)
- If behind reverse proxy, make sure WebSocket upgrades are configured

**Real-time updates not working:**
- Check PubSub is broadcasting: Look for broadcast calls in code
- Verify LiveView is subscribed: Check `mount/3` has `Phoenix.PubSub.subscribe/2`
- Check topic names match exactly

### Performance Issues

**Slow page loads:**
- Check database queries: Enable query logging in `config/dev.exs`:
  ```elixir
  config :app_backend, AppBackend.Repo, log: :info
  ```
- Look for N+1 queries (loading associations in loops)
- Add database indexes for frequently queried columns

**High memory usage:**
- Check for memory leaks in GenServers (accumulating state)
- Review ETS table sizes
- Limit concurrent simulations if needed

### Getting Help

If you're stuck:

1. **Check the logs:**
   ```bash
   # Application logs
   tail -f log/dev.log
   
   # Or if using Docker
   docker logs -f phoenix-unified-app
   ```

2. **Use IEx (interactive Elixir shell):**
   ```bash
   # Connect to running app
   iex -S mix
   
   # Or with Docker
   docker exec -it phoenix-unified-app iex -S mix
   ```

3. **Check Phoenix documentation:**
   - https://hexdocs.pm/phoenix/
   - https://hexdocs.pm/phoenix_live_view/

4. **Look at existing code:** Most patterns you need are probably already implemented somewhere in the codebase.

---

## Additional Notes

### Code Style

We follow standard Elixir conventions:
- Use `mix format` to format code
- Prefer pipes (`|>`) for data transformations
- Use pattern matching extensively
- Keep functions small and focused

### Git Workflow

We use a simple workflow:
- `main` branch is stable
- Feature branches for new work
- Pull requests for code review

### Dependencies

Key dependencies you should know about:
- **Phoenix** - Web framework
- **Phoenix LiveView** - Real-time UI updates
- **Ecto** - Database layer
- **Tortoise** - MQTT client
- **Tailwind CSS** - Styling
- **esbuild** - JavaScript bundling

See `app/mix.exs` for the full list.

### Environment Variables

Development uses `config/dev.exs`. For production, use environment variables (see `config/runtime.exs`). Key ones:
- `DATABASE_URL` - PostgreSQL connection string
- `SECRET_KEY_BASE` - Secret for signing cookies
- `MQTT_HOST` / `MQTT_PORT` - MQTT broker location
- `PHX_HOST` - Public hostname (for URL generation)

---

That's the guide. If something's missing or unclear, that's on us - feel free to update this doc as you figure things out. Good luck!

