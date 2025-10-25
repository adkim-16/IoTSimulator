#!/bin/sh
set -e

echo "Running database migrations..."
if ! mix ecto.migrate; then
  echo "Migration failed — checking if database exists..."
  if ! mix ecto.dump --quiet > /dev/null 2>&1; then
    echo "Database not found — creating and seeding..."
    mix ecto.create && mix ecto.migrate && mix run priv/repo/seeds.exs
  else
    echo "Database exists — skipping create/seed."
  fi
fi

echo "Starting Phoenix server..."
exec mix phx.server