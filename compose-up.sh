#!/bin/bash

# Rebuild the simulation image via its profile
echo "Rebuilding iot-simulation image..."
docker compose --profile build-only build

# Run docker compose with all arguments passed to the script
echo "Running Docker Compose..."
docker compose up --build "$@"