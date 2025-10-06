# FROM elixir:1.15-alpine
# RUN apk add --no-cache build-base npm git openssl inotify-tools
# WORKDIR /app
# COPY mix.exs mix.lock ./

# RUN mix local.hex --force && mix local.rebar --force
# RUN mix deps.get && mix deps.compile

# # Copy assets first to install npm dependencies correctly
# COPY assets ./assets
# RUN npm install --prefix assets

# # Copy rest of app
# COPY . .

# # RUN mix local.hex --force
# # RUN mix local.rebar --force
# # RUN mix deps.get
# # RUN mix deps.compile

# # COPY . .
# # RUN npm install --prefix assets

# RUN mix compile

# # RUN mix assets.setup
# RUN mix assets.deploy

# EXPOSE 4000
# CMD ["mix", "phx.server"]
FROM elixir:1.15-alpine
RUN apk add --no-cache build-base npm git openssl inotify-tools
RUN apk add --no-cache docker-cli

WORKDIR /app
COPY mix.exs mix.lock ./

RUN mix local.hex --force && mix local.rebar --force
RUN mix deps.get && mix deps.compile

COPY . .
RUN mix compile

RUN mix assets.setup
RUN mix assets.deploy

EXPOSE 4000
CMD ["sh", "-c", "mix ecto.drop && mix ecto.create && mix ecto.migrate && mix run priv/repo/seeds.exs && mix phx.server"]