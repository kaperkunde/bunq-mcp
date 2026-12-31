#!/usr/bin/env bash
# Prints docs/pcp-service.yaml with its image replaced by the one given.
#
#   scripts/pcp-definition.sh <repository>@sha256:<digest>
set -euo pipefail

image="${1:-}"
if ! [[ "$image" =~ ^[a-z0-9][a-z0-9./:_-]*@sha256:[0-9a-f]{64}$ ]]; then
  echo "Not an image pinned by digest: $image" >&2
  exit 1
fi
# The comments are about the file in the repository, so they are left out.
awk -v image="$image" '
  /^#/ { next }
  /^image:/ { print "image: " image; n++; next }
  { print }
  END { if (n != 1) { print "Expected exactly one image line" > "/dev/stderr"; exit 1 } }
' "$(dirname "$0")/../docs/pcp-service.yaml"
