#!/bin/sh
set -eu

export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
if ! command -v rsvg-convert >/dev/null 2>&1; then
  echo "error: Install librsvg with 'brew install librsvg' to build the app icon." >&2
  exit 1
fi

svg="$1"
icons="$2/AppIcon.appiconset"
mkdir -p "$icons"
printf '%s\n' '{"info":{"author":"xcode","version":1},"images":[' > "$icons/Contents.json"
separator=""
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    pixels=$((size * scale))
    name="icon_${size}x${size}@${scale}x.png"
    rsvg-convert -w "$pixels" -h "$pixels" -o "$icons/$name" "$svg"
    printf '%s{"idiom":"mac","size":"%sx%s","scale":"%sx","filename":"%s"}\n' \
      "$separator" "$size" "$size" "$scale" "$name" >> "$icons/Contents.json"
    separator=","
  done
done
printf '%s\n' ']}' >> "$icons/Contents.json"
