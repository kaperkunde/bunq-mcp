#!/usr/bin/env bash
# Publishes the PCP service definition of a released image, with that image
# pinned, beside it in the registry: a one-file layer on the image itself,
# which prints it (docker run --rm <repository>:pcp-service-<version>).
#
#   scripts/publish-pcp-definition.sh <repository> <image digest> <version>
#
# Then checks it as someone installing gets it: pulled without this job's
# sign-in, it is the definition made here, and the image it pins starts
# read-only and is healthy. Docker is signed in, with a buildx builder that
# builds for more than one platform.
set -euo pipefail

repository="$1" digest="$2" version="$3"
image="$repository@$digest"
tag="$repository:pcp-service-$version"

work="$(mktemp -d)"
container=""
cleanup() {
  [ -z "$container" ] || docker rm -fv "$container" > /dev/null
  rm -rf "$work"
}
trap cleanup EXIT
mkdir "$work/context" "$work/anonymous"

"$(dirname "$0")/pcp-definition.sh" "$image" > "$work/context/pcp-service.yaml"
docker buildx build --platform linux/amd64,linux/arm64 --provenance=false \
  --push -t "$tag" -f - "$work/context" << DOCKERFILE
FROM $image
COPY --chmod=444 pcp-service.yaml /pcp-service.yaml
HEALTHCHECK NONE
CMD ["cat", "/pcp-service.yaml"]
DOCKERFILE

export DOCKER_CONFIG="$work/anonymous"
docker run --rm --pull always "$tag" > "$work/published.yaml"
cmp "$work/context/pcp-service.yaml" "$work/published.yaml"

pinned="$(awk '$1 == "image:" { print $2 }' "$work/published.yaml")"
container="$(docker run -d --pull always -p 127.0.0.1::8080 \
  --read-only --cap-drop ALL --security-opt no-new-privileges \
  -e BUNQ_API_KEY=sandbox_0000000000000000000000000000000000000000000000 \
  -e BUNQ_ENVIRONMENT=sandbox \
  -e MCP_AUTH_TOKEN=ci-token-0123456789abcdef \
  "$pinned")"
address="$(docker port "$container" 8080/tcp)"
for _ in $(seq 1 20); do
  if curl -fsS "http://$address/health"; then
    echo
    echo "Published $tag for $pinned"
    exit 0
  fi
  sleep 1
done
echo "The pinned image did not become healthy: $pinned" >&2
docker logs "$container" >&2
exit 1
