#!/bin/bash

# Make sure there are no simulation containers running
echo "Checking for existing simulation containers..."
containers=$(docker ps -q --filter "name=^sim_" --filter "name=^simulation_" --filter "name=^simulation_sim_")
if [ -z "$containers" ]; then
  echo "No simulation containers found."
else
  echo "Found simulation containers: $containers"
  docker rm -f $containers
  echo "Simulation containers stopped and removed."
fi

# Rebuild the simulation image via its profile
echo "Rebuilding iot-simulation image..."
docker compose --profile build-only build

# Run docker compose with all arguments passed to the script
echo "Running Docker Compose..."
docker compose up --build "$@"