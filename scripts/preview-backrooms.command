#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
exec ./scripts/run-godot.command --script "$PWD/scripts/preview-backrooms.gd" "$@"
