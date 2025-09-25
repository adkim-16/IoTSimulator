FROM elixir:1.15-alpine
RUN apk add --no-cache build-base npm git openssl inotify-tools
WORKDIR /app
COPY mix.exs mix.lock ./

RUN mix local.hex --force
RUN mix local.rebar --force
RUN mix deps.get
RUN mix deps.compile

COPY . .
RUN npm install --prefix assets
RUN mix compile

RUN mix assets.setup
RUN mix assets.deploy

EXPOSE 4000
CMD ["mix", "phx.server"]