#!/usr/bin/env bash
# Loads env from the Secret Manager JSON file Cloud Run mounts, then starts NocoDB.
# Mount path is controlled by the Cloud Run service (--set-secrets=/secrets/nocodb-production=...).
set -euo pipefail

SECRET_FILE="${NC_SECRET_FILE:-/secrets/nocodb-production}"

if [[ -f "$SECRET_FILE" ]]; then
  # Export every key from the JSON object into the environment without printing values.
  # Use Node (always present in the image) — python3 is not guaranteed in the slim runtime.
  eval "$(
    node --input-type=module - "$SECRET_FILE" <<'JS'
import fs from 'node:fs'

const data = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'))
const skip = new Set(['PORT', 'HOSTNAME', 'K_SERVICE', 'K_REVISION', 'K_CONFIGURATION'])
for (const [key, raw] of Object.entries(data)) {
  if (raw == null) continue
  if (skip.has(key) && process.env[key]) continue
  const value = typeof raw === 'object' ? JSON.stringify(raw) : String(raw)
  // bash-safe single-quoted export
  const quoted = `'${value.replace(/'/g, `'\\''`)}'`
  process.stdout.write(`export ${key}=${quoted}\n`)
}
JS
  )"
fi

exec node packages/nocodb/docker/main.js
