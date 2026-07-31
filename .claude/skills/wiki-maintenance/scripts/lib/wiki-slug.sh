#!/opt/homebrew/bin/bash
# Shared nested→hyphen slug helper for GitHub wiki URLs.
# Sourced by sync-github-wiki-slugs.sh and push-wiki.sh (do not execute standalone).
#
# Optics/Foo.md → Optics-Foo
# TypeTheory/Optics/Yoneda → TypeTheory-Optics-Yoneda (path without .md)

wiki_slug_for() {
    local rel="${1:?path required}"
    rel="${rel#./}"
    rel="${rel%.md}"
    echo "${rel}" | tr '/' '-'
}
