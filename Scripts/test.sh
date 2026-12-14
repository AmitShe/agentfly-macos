#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT
for TEST in MonitorTests ToastTests; do
  SOURCES=("$ROOT/Sources/AppLanguage.swift" "$ROOT/Sources/CodexMonitor.swift"
           "$ROOT/Sources/AgentControl.swift" "$ROOT/Sources/StatusToasts.swift")
  if [ "$TEST" = ToastTests ]; then SOURCES+=("$ROOT/Sources/ToastPresenter.swift"); fi
  /usr/bin/xcrun swiftc -swift-version 5 -warnings-as-errors \
    -module-cache-path "$BUILD/cache" "${SOURCES[@]}" "$ROOT/Tests/$TEST.swift" \
    -lsqlite3 -framework UserNotifications -o "$BUILD/$TEST"
  "$BUILD/$TEST"
done
