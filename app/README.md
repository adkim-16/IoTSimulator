# Simulation State Manager

The application uses a **GenServer-based state management system** to maintain persistent real-time state for each running IoT simulation. This ensures that simulation data persists across user sessions and enables multiple users to view the same simulation simultaneously.

1. **SimulationState GenServer** (`lib/app_backend/simulation_state.ex`)
   - One GenServer process per active simulation
   - Registered in `SimulationRegistry` by simulation ID
   - Subscribes to MQTT device updates via Phoenix PubSub
   - Maintains device data, counts, and metadata in memory
   - Takes in telemetry messages from "device_updates:#{simulation_id}"
   - Brodcasts to "simulation_state:#{simulation_id}" the entire page state every time it changes

2. **SimulationSupervisor** (`lib/app_backend/simulation_supervisor.ex`)
   - DynamicSupervisor managing all SimulationState GenServers
   - Handles lifecycle (start/stop) of simulation processes
   - Automatically restarts crashed GenServers

3. **SimulationRegistry**
   - Registry for looking up SimulationState processes by ID
   - Enables multiple parts of the application to access the same state

4. **DeviceControlLive**
   - State is fetched from a persistent SimulationState GenServer
   - Device updates are handled by the GenServer, LiveView just displays them
   - State persists even when users navigate away
   - Multiple users can view the same simulation with synchronized data
   - Now takes in data from "simulation_state:#{simulation_id}" and updates the LiveView socket anytime the simulation state changes