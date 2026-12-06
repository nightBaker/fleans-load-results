#!/usr/bin/env bash
# build.sh <worktree> <tag>
set -euo pipefail
export PATH=~/.dotnet:$PATH DOTNET_CLI_TELEMETRY_OPTOUT=1
ROOT="$1"; TAG="$2"; WORK="$(mktemp -d)"
for pair in "Fleans.Api fleans-api" "Fleans.WorkerHost fleans-worker" "Fleans.E2E.ExternalWorker fleans-external-worker"; do
  set -- $pair
  dotnet publish "$ROOT/src/Fleans/$1/$1.csproj" -c Release -o "$WORK/$1/app" --nologo -v q 2>&1 | grep -E "error" || true
  printf 'FROM mcr.microsoft.com/dotnet/aspnet:11.0\nWORKDIR /app\nCOPY app/ .\nENV ASPNETCORE_HTTP_PORTS=8080\nUSER $APP_UID\nENTRYPOINT ["/app/%s"]\n' "$1" > "$WORK/$1/Dockerfile"
  docker build -q -t "$2:$TAG" "$WORK/$1"
done
rm -rf "$WORK"
