#!/usr/bin/env bash
# Starts the released image, as its PCP service definition pins it, read-only
# and waits until it is healthy. kk-service-release runs this before it moves
# a tag (image.yml), with the image in SERVICE_IMAGE and docker not signed in,
# so the image is pulled as someone installing it does.
set -euo pipefail

container="$(docker run -d --pull always -p 127.0.0.1::8080 \
  --read-only --cap-drop ALL --security-opt no-new-privileges \
  -e BUNQ_API_KEY=sandbox_0000000000000000000000000000000000000000000000 \
  -e BUNQ_ENVIRONMENT=sandbox \
  -e MCP_AUTH_TOKEN=ci-token-0123456789abcdef \
  "$SERVICE_IMAGE")"
trap 'docker rm -fv "$container" > /dev/null' EXIT
address="$(docker port "$container" 8080/tcp)"
for _ in $(seq 1 20); do
  if curl -fsS "http://$address/health"; then
    echo
    exit 0
  fi
  sleep 1
done
echo "The released image did not become healthy: $SERVICE_IMAGE" >&2
docker logs "$container" >&2
exit 1
