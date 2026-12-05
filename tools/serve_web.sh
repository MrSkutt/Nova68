#!/bin/sh
# Builds Nova 68 for the browser and serves it at http://localhost:8068
# (needs the wasm-tools workload: sudo dotnet workload install wasm-tools).
set -e
cd "$(dirname "$0")/.."
dotnet publish src/Nova68.Web -c Release -o out/web
echo "Nova 68 at http://localhost:8068 (Ctrl+C stops)"
cd out/web/wwwroot && python3 -m http.server 8068 --bind 127.0.0.1
