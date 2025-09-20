# Use the official Elixir image
FROM elixir:1.14-alpine

# Set environment vars
ENV MIX_ENV=prod \
    LANG=C.UTF-8 \
    TERM=xterm

# Install dependencies (build tools)
RUN apk add --no-cache \
    build-base \
    git \
    bash

# Create app directory
WORKDIR /app

# Copy mix files
COPY mix.exs mix.lock ./

# Get dependencies
RUN mix local.hex --force && \
    mix local.rebar --force && \
    mix deps.get

# Copy source files
COPY lib lib

# Compile app
RUN mix compile

# Default command to run the simulation
CMD ["mix", "run", "--no-halt"]
