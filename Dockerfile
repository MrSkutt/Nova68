# Nova 68 for the browser, served by Caddy:  docker compose up -d  (compose.yaml), then
# http://<the server>:8068. The machine runs in each visitor's browser, with a drive of its own
# kept there; the server only hands out the files. src/Nova68.Web/SERVING.txt tells more.

# The machine built to WebAssembly, with its drive (HD/system and HD/examples) packed beside it.
# Built once, on the building computer's own platform: what comes out is the same everywhere.
FROM --platform=$BUILDPLATFORM mcr.microsoft.com/dotnet/sdk:11.0 AS build
RUN apt-get update \
 && apt-get install -y --no-install-recommends cmake make gcc libc6-dev python3 \
 && rm -rf /var/lib/apt/lists/* \
 && dotnet workload install wasm-tools
WORKDIR /src
COPY . .
RUN dotnet publish src/Nova68.Web -c Release -o /out

FROM caddy:2-alpine
COPY docker/Caddyfile /etc/caddy/Caddyfile
COPY --from=build /out/wwwroot /srv/nova68
EXPOSE 8068
