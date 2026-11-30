#!/usr/bin/env bash
# GLB (Alqami 8, meshopt/Draco-compressed) → plain GLB → USDZ, plus artifact-models.json with sizes and SHA-256.
# Usage: bash scripts/build_models.sh Alqami/Resources/Data/artifacts.json out
# Needs: node with scripts/node_modules (see models.yml), and Blender 4.2+ on PATH.
set -euo pipefail
CATALOG="$1"
OUT="$2"
WORK="$(mktemp -d)"
mkdir -p "$OUT"
HERE="$(cd "$(dirname "$0")" && pwd)"

node -e '
const list = require(require("path").resolve(process.argv[1]));
for (const a of list) if (a.glb) console.log(a.id + "\t" + a.glb.split("?")[0]);
' "$CATALOG" > "$WORK/list.tsv"

while IFS=$'\t' read -r id url; do
  safe=$(printf '%s' "$id" | sed 's/[^A-Za-z0-9._-]/_/g')
  [ -f "$OUT/$safe.usdz" ] && continue
  echo "== $id"
  if ! curl -sfL "$url" -o "$WORK/in.glb"; then echo "   download failed, skipped"; continue; fi
  node "$HERE/decompress_glb.mjs" "$WORK/in.glb" "$WORK/plain.glb" || { echo "   decompress failed, skipped"; continue; }
  blender -b --factory-startup -P "$HERE/glb_to_usdz.py" -- "$WORK/plain.glb" "$OUT/$safe.usdz" > "$WORK/blender.log" 2>&1 \
    || { echo "   blender failed, skipped"; tail -5 "$WORK/blender.log"; continue; }
done < "$WORK/list.tsv"

# Blender writes Z-up USD; RealityKit wants Y-up.
python3 "$HERE/usdz_y_up.py" "$OUT"/*.usdz

node -e '
const fs = require("fs"), path = require("path"), crypto = require("crypto");
const [catalog, out] = process.argv.slice(1);
const list = require(path.resolve(catalog));
const manifest = [];
for (const a of list) {
  const file = a.id.replace(/[^A-Za-z0-9._-]/g, "_") + ".usdz";
  const p = path.join(out, file);
  if (!fs.existsSync(p)) continue;
  const data = fs.readFileSync(p);
  manifest.push({ id: a.id, file, bytes: data.length, sha256: crypto.createHash("sha256").update(data).digest("hex") });
}
fs.writeFileSync(path.join(out, "artifact-models.json"), JSON.stringify(manifest, null, 1));
console.log("converted", manifest.length, "of", list.length);
' "$CATALOG" "$OUT"
