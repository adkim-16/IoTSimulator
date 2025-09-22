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
