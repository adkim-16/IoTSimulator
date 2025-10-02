#!/bin/bash

echo "Stopping and removing all simulation containers..."

# List all running containers with names starting with sim_ or simulation_sim_
containers=$(docker ps -q --filter "name=^sim_" --filter "name=^simulation_" --filter "name=^simulation_sim_")

if [ -z "$containers" ]; then
  echo "No simulation containers found."
else
  echo "Found simulation containers: $containers"
  docker rm -f $containers
  echo "Simulation containers stopped and removed."
fi

echo "Running docker compose down..."
docker compose down