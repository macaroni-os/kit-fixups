#!/bin/bash
# Retrieve the latest containers/storage tag from the container-libs
# monorepo and the latest containers/shortnames tag, then expose them
# to the spec as vars plus their tarball artefacts.
set -euo pipefail

output_file=$2

storage_pv=$(git ls-remote --tags \
  https://github.com/podman-container-tools/container-libs.git \
  'refs/tags/storage/v*' \
  | awk '{print $2}' \
  | sed -e 's#^refs/tags/storage/v##' -e 's/\^{}//' \
  | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' \
  | sort -V | tail -n1)

shortnames_pv=$(git ls-remote --tags \
  https://github.com/containers/shortnames.git \
  'refs/tags/v*' \
  | awk '{print $2}' \
  | sed -e 's#^refs/tags/v##' -e 's/\^{}//' \
  | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' \
  | sort -V | tail -n1)

if [ -z "${storage_pv}" ] || [ -z "${shortnames_pv}" ]; then
  echo "Unable to retrieve latest containers/storage or containers/shortnames tag" >&2
  exit 1
fi

cat > "${output_file}" <<EOF
vars:
  storage_pv: "${storage_pv}"
  shortnames_pv: "${shortnames_pv}"
artefacts:
  - url: "https://github.com/podman-container-tools/container-libs/archive/refs/tags/storage/v${storage_pv}.tar.gz"
    name: "containers-storage-${storage_pv}.tar.gz"
  - url: "https://github.com/containers/shortnames/archive/refs/tags/v${shortnames_pv}.tar.gz"
    name: "containers-shortnames-${shortnames_pv}.tar.gz"
EOF
