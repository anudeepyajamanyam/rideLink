#!/usr/bin/env bash
set -euo pipefail

# Build regional PMTiles from Protomaps daily build (run on laptop/CI, not phone).
# Prerequisite: install pmtiles CLI from https://github.com/protomaps/go-pmtiles/releases
# Usage: ./build_pmtiles.sh <source.pmtiles-or-url>

SOURCE="${1:-https://build.protomaps.com/20250101.pmtiles}"
OUT_DIR="./out"
mkdir -p "$OUT_DIR"

echo "Extracting Nandi Hills & Chikkaballapur..."
pmtiles extract "$SOURCE" "$OUT_DIR/nandi_hills.pmtiles" --bbox=77.45,13.15,77.88,13.55 --maxzoom=15

echo "Extracting Coorg (Kodagu)..."
pmtiles extract "$SOURCE" "$OUT_DIR/coorg.pmtiles" --bbox=75.35,12.00,76.20,12.75 --maxzoom=15

echo "Extracting Western Ghats (Chikmagalur - Agumbe)..."
pmtiles extract "$SOURCE" "$OUT_DIR/western_ghats.pmtiles" --bbox=74.95,13.05,76.00,13.85 --maxzoom=14

echo "Done. Upload files in $OUT_DIR/ to your Cloudflare R2 bucket."
