#!/usr/bin/env bash
# Builds the site with the docs of each ggrt release.
#
#   ./build.sh            build into public/
#   ./build.sh server     preview at http://localhost:1313
#
# /docs/ has the latest release. Older minor versions are under
# /docs/vX.Y/, each from its latest patch release. Releases whose docs/
# has no _index.md predate the site and are skipped. /docs/dev/ has
# master's docs, unless /docs/ already does.
#
# Environment:
#   GGRT_REPO  ggrt git repo to read docs from (default: GitHub, or
#              GGRT_DOCS's checkout)
#   REF        ggrt ref for /docs/ instead of the latest release, e.g. master
#   KEEP       number of older minor versions to publish (default: 3)
#   GGRT_DOCS  a local docs/ dir for /docs/dev/ instead of master's, e.g.
#              ../ggrt/docs to preview docs changes
set -euo pipefail
cd "$(dirname "$0")"

repo=${GGRT_REPO:-https://github.com/roggnet/ggrt}
keep=${KEEP:-3}
build=build
config=$build/hugo.toml

rm -rf "$build"
mkdir -p "$build/docs"
cp hugo.toml "$config"

cat >>"$config" <<EOF

[[module.mounts]]
  source = 'content'
  target = 'content'
EOF

# mount_docs <dir> <section> <ref> <url>
mount_docs() {
  cat >>"$config" <<EOF

[[module.mounts]]
  source = '$1'
  target = 'content/$2'
  files = ['! README.md']

[[cascade]]
  [cascade.params]
    ref = '$3'
    excludeSearch = $([ "$2" = docs ] && echo false || echo true)
  [cascade.target]
    path = '{/$2,/$2/**}'
EOF
  if [ "$2" != docs ]; then
    cat >>"$config" <<EOF

[[cascade]]
  [cascade.params.sidebar]
    exclude = true
  [cascade.target]
    path = '/$2'
EOF
  fi
  permalinks+="  '$2' = '$4:sections[1:]/:contentbasename/'"$'\n'
  sections+="  '$2' = '$4:sections[1:]/'"$'\n'
}

# add_version <name> <section> <url>
versions=0
add_version() {
  versions=$((versions + 1))
  cat >>"$config" <<EOF

[[menu.version]]
  name = '$1'
  url = '$3'
  weight = $versions
  [menu.version.params]
    section = '$2'
EOF
}

permalinks=""
sections=""

if [ -n "${GGRT_DOCS:-}" ]; then
  if [ ! -f "$GGRT_DOCS/_index.md" ]; then
    echo "$GGRT_DOCS/_index.md not found: GGRT_DOCS must be a ggrt docs/ dir" >&2
    exit 1
  fi
fi

# With GGRT_DOCS, read releases from its checkout: cloning is slow.
git=
if [ -n "${GGRT_DOCS:-}" ] && [ -z "${GGRT_REPO:-}" ]; then
  git=$(git -C "$GGRT_DOCS" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)
fi
if [ -z "$git" ]; then
  git=$build/ggrt.git
  git clone -q --bare --filter=blob:none "$repo" "$git"
fi

# Latest patch release of each minor version, newest first.
releases=()
last_minor=""
for tag in $(git -C "$git" tag -l 'v*' --sort=-v:refname | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$'); do
  minor=${tag%.*}
  [ "$minor" = "$last_minor" ] && continue
  last_minor=$minor
  git -C "$git" cat-file -e "$tag:docs/_index.md" 2>/dev/null || continue
  releases+=("$tag")
done

latest=${REF:-}
if [ -z "$latest" ]; then
  if [ ${#releases[@]} -eq 0 ]; then
    echo "No release has site docs yet, using master" >&2
    latest=master
  else
    latest=${releases[0]}
  fi
fi

older=()
for tag in ${releases[@]+"${releases[@]}"}; do
  [ "${tag%.*}" = "${latest%.*}" ] && continue
  [ ${#older[@]} -ge "$keep" ] && break
  older+=("$tag")
done

export_docs() {
  mkdir -p "$build/docs/$2"
  git -C "$git" archive "$1" docs | tar -x -C "$build/docs/$2" --strip-components=1
}

export_docs "$latest" latest
mount_docs "$build/docs/latest" docs "$latest" /docs/

dev=
if [ -n "${GGRT_DOCS:-}" ] || [ "$latest" != master ]; then dev=1; fi

label=$latest
case $latest in v*) label="${latest%.*} (latest)" ;; esac
add_version "$label" docs /docs/

if [ -n "$dev" ]; then
  dev_docs=${GGRT_DOCS:-}
  if [ -z "$dev_docs" ]; then
    export_docs master dev
    dev_docs=$build/docs/dev
  fi
  mount_docs "$dev_docs" docs-dev master /docs/dev/
  add_version 'dev (unreleased)' docs-dev /docs/dev/
fi

for tag in ${older[@]+"${older[@]}"}; do
  minor=${tag%.*}
  export_docs "$tag" "$minor"
  mount_docs "$build/docs/$minor" "docs-$minor" "$tag" "/docs/$minor/"
  add_version "$minor" "docs-$minor" "/docs/$minor/"
done

printf '\n[permalinks.page]\n%s\n[permalinks.section]\n%s' "$permalinks" "$sections" >>"$config"

if [ "${1:-}" = server ]; then
  hugo server --config "$config"
else
  hugo --config "$config" --minify
fi
