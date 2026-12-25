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
#   GGRT_REPO  ggrt git repo to read docs from (default: GitHub)
#   REF        ggrt ref for /docs/ instead of the latest release, e.g. master
#   KEEP       number of older minor versions to publish (default: 3)
#   GGRT_DOCS  a local docs/ dir for /docs/, with no older versions, e.g.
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

# version_menu <name> <url>
version_menu() {
  cat >>"$config" <<EOF

[[menu.main]]
  name = '$1'
  parent = 'version'
  url = '$2'
EOF
}

permalinks=""
sections=""

if [ -n "${GGRT_DOCS:-}" ]; then
  if [ ! -f "$GGRT_DOCS/_index.md" ]; then
    echo "$GGRT_DOCS/_index.md not found: GGRT_DOCS must be a ggrt docs/ dir" >&2
    exit 1
  fi
  mount_docs "$GGRT_DOCS" docs master /docs/
else
  git=$build/ggrt.git
  git clone -q --bare --filter=blob:none "$repo" "$git"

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
  [ "$latest" = master ] || dev=1

  if [ -n "$dev" ] || [ ${#older[@]} -gt 0 ]; then
    label=$latest
    case $latest in v*) label=${latest%.*} ;; esac
    cat >>"$config" <<EOF

[[menu.main]]
  identifier = 'version'
  name = 'Versions'
  weight = 2
EOF
    version_menu "$label (latest)" /docs/
    if [ -n "$dev" ]; then
      export_docs master dev
      mount_docs "$build/docs/dev" docs-dev master /docs/dev/
      version_menu 'dev (unreleased)' /docs/dev/
    fi
    for tag in ${older[@]+"${older[@]}"}; do
      minor=${tag%.*}
      export_docs "$tag" "$minor"
      mount_docs "$build/docs/$minor" "docs-$minor" "$tag" "/docs/$minor/"
      version_menu "$minor" "/docs/$minor/"
    done
  fi
fi

printf '\n[permalinks.page]\n%s\n[permalinks.section]\n%s' "$permalinks" "$sections" >>"$config"

if [ "${1:-}" = server ]; then
  hugo server --config "$config"
else
  hugo --config "$config" --minify
fi
