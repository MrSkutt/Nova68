# Nova 68 for the browser, served by Caddy:  docker compose up -d  (compose.yaml), then
# http://<the server>:8068. The machine runs in each visitor's browser, with a drive of its own
# kept there; the server hands out the files, and its relay makes the connections programs in the
# page ask for (NOVA68_RELAY_PORTS). src/Nova68.Web/SERVING.txt tells more.

# The machine built to WebAssembly, with its drive (HD/system and HD/examples) packed beside it.
# Built once, on the building computer's own platform: what comes out is the same everywhere.
FROM --platform=$BUILDPLATFORM mcr.microsoft.com/dotnet/sdk:11.0 AS build
RUN apt-get update \
 && apt-get install -y --no-install-recommends cmake make gcc libc6-dev python3 \
 && rm -rf /var/lib/apt/lists/* \
 && dotnet workload install wasm-tools
WORKDIR /src
COPY . .
# The commit it is built from (the workflow gives it: .git is not copied), shown in NovaOS's About box
ARG SOURCE_REVISION=
RUN dotnet publish src/Nova68.Web -c Release -o /out -p:SourceRevisionId=$SOURCE_REVISION

# The relay (programs in the page connect to other computers through the server), for the image's
# own platform: built on the building computer's, a self-contained program for Alpine's musl
FROM --platform=$BUILDPLATFORM mcr.microsoft.com/dotnet/sdk:11.0 AS relay
ARG TARGETARCH
WORKDIR /src
COPY Directory.Build.props ./
COPY src/Nova68.Relay src/Nova68.Relay
COPY src/Nova68.Core/LinkRooms.cs src/Nova68.Core/LinkRooms.cs
RUN case "$TARGETARCH" in arm64) rid=linux-musl-arm64 ;; *) rid=linux-musl-x64 ;; esac \
 && dotnet publish src/Nova68.Relay -c Release -r $rid --self-contained -p:PublishTrimmed=true -p:DebugType=none -o /relay

FROM caddy:2-alpine
# (what .NET wants of Alpine: its C++ library, and OpenSSL for TLS)
RUN apk add --no-cache libstdc++ libgcc libssl3 ca-certificates
COPY docker/Caddyfile /etc/caddy/Caddyfile
COPY docker/start.sh /start.sh
COPY --from=build /out/wwwroot /srv/nova68
COPY --from=relay /relay /relay
EXPOSE 8068
CMD ["/bin/sh", "/start.sh"]
