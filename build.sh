#!/usr/bin/env bash
#
# Multi-arch build, tag and push for darkynt/route53-ddns
#
# Usage:
#   ./build.sh              # build & push :latest
#   ./build.sh 1.0.1        # build & push :1.0.1 and :latest
#   PUSH=0 ./build.sh       # build only (load :latest per-arch images locally)
#
# Optional CI login (otherwise assumes you're already `docker login`ed):
#   DOCKER_USERNAME=darkynt DOCKER_PASSWORD=xxx ./build.sh
#
set -euo pipefail

IMAGE="darkynt/route53-ddns"
VERSION="${1:-latest}"
PUSH="${PUSH:-1}"

# platform|dockerfile|arch-suffix
BUILDS=(
  "linux/amd64|Dockerfile.i86|amd64"
  "linux/arm/v7|Dockerfile.arm|armv7"
)

cd "$(dirname "$0")"

if [[ -n "${DOCKER_PASSWORD:-}" ]]; then
  echo "$DOCKER_PASSWORD" | docker login -u "${DOCKER_USERNAME:-darkynt}" --password-stdin
fi

BUILDER="route53-ddns-builder"
if ! docker buildx inspect "$BUILDER" >/dev/null 2>&1; then
  docker buildx create --name "$BUILDER" --driver docker-container --use >/dev/null
else
  docker buildx use "$BUILDER"
fi
docker buildx inspect --bootstrap >/dev/null

TAGS=()
if [[ "$VERSION" == "latest" ]]; then
  TAGS=(latest)
else
  TAGS=("$VERSION" latest)
fi

PER_ARCH_IMAGES=()
FINAL_TAGS=()
for tag in "${TAGS[@]}"; do
  FINAL_TAGS+=("-t" "$IMAGE:$tag")
done

for entry in "${BUILDS[@]}"; do
  IFS='|' read -r platform dockerfile suffix <<< "$entry"
  stage_tag="$IMAGE:build-$VERSION-$suffix"
  echo "==> Building $platform ($dockerfile) as $stage_tag"
  docker buildx build \
    --platform "$platform" \
    -f "$dockerfile" \
    -t "$stage_tag" \
    $( [[ "$PUSH" == "1" ]] && echo "--push" || echo "--load" ) \
    .
  PER_ARCH_IMAGES+=("$stage_tag")
done

if [[ "$PUSH" == "1" ]]; then
  echo "==> Creating multi-arch manifest: ${FINAL_TAGS[*]}"
  docker buildx imagetools create "${FINAL_TAGS[@]}" "${PER_ARCH_IMAGES[@]}"
  echo "==> Pushed: $(IFS=', '; echo "${TAGS[@]/#/$IMAGE:}")"
else
  echo "==> Local only. Per-arch images:"
  printf '    %s\n' "${PER_ARCH_IMAGES[@]}"
fi
