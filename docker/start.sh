#!/bin/sh
# The image's start: the relay (unless NOVA68_RELAY is off, when it ends at once) beside Caddy,
# which serves the page and passes /relay to it. Caddy is the one Docker watches.
/relay/nova68-relay &
exec caddy run --config /etc/caddy/Caddyfile --adapter caddyfile
