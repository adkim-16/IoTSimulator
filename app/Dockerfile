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

COPY entrypoint.sh /app/entrypoint.sh
RUN chmod +x /app/entrypoint.sh

EXPOSE 4000
CMD ["/app/entrypoint.sh"]
