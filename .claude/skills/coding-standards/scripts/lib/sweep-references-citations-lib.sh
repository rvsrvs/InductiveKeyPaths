#!/opt/homebrew/bin/bash
# sweep-references-citations-lib.sh — sourceable rewrite loop.
# Not an executable. No set -e. Do not clobber SCRIPT_DIR.

[[ -n "${_SWEEP_REFERENCES_CITATIONS_LIB_SOURCED:-}" ]] && return 0
_SWEEP_REFERENCES_CITATIONS_LIB_SOURCED=1

sweep_rewrite_files() {
    local dry_run="$1" sed_prog="$2"
    shift 2
    local f changed=0 tmp
    for f in "$@"; do
        if ! sed -E "$sed_prog" "$f" | cmp -s - "$f"; then
            changed=$((changed + 1))
            if [ "$dry_run" -eq 1 ]; then
                echo "would rewrite: $f"
            else
                tmp="$(mktemp)"
                sed -E "$sed_prog" "$f" >"$tmp"
                cat "$tmp" >"$f"
                rm -f "$tmp"
                echo "rewrote: $f"
            fi
        fi
    done
    echo "sweep: $changed file(s) $([ "$dry_run" -eq 1 ] && echo 'would change' || echo 'changed')"
}
