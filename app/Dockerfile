FROM elixir:1.15-alpine
RUN apk add --no-cache build-base npm git openssl inotify-tools
WORKDIR /app
COPY mix.exs mix.lock ./

RUN mix local.hex --force
RUN mix local.rebar --force
RUN mix deps.get
RUN mix deps.compile

COPY . .
RUN mix compile

EXPOSE 4000
CMD ["sh", "-c", "mix ecto.create && mix ecto.migrate && mix run priv/repo/seeds.exs && mix phx.server"]