#!/bin/bash

# Ensure the mqtt-net network exists
if ! docker network inspect mqtt-net >/dev/null 2>&1; then
  echo "🛠  Creating external Docker network 'mqtt-net'..."
  docker network create mqtt-net
else
  echo "✅ External Docker network 'mqtt-net' already exists."
fi

# Rebuild the simulation image via its profile
echo "🔧 Rebuilding iot-simulation image..."
docker compose --profile build-only build

# Run docker compose with all arguments passed to the script
echo "🚀 Running Docker Compose..."
docker compose up --build "$@"