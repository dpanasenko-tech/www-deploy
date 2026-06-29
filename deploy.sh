#!/usr/bin/env bash
set -euo pipefail

PROJECTS_DIR="/root/projects"
DATE=$(date +%Y-%m-%d)

die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }

list_landings() {
    for d in "$PROJECTS_DIR"/*/; do
        [[ -d "${d}repo/html" && -d "${d}dev" ]] || continue
        basename "$d"
    done
}

next_release_tag() {
    local releases_dir="$1/releases"
    local n=1
    while [[ -e "$releases_dir/v${DATE}-${n}" ]]; do (( n++ )); done
    echo "v${DATE}-${n}"
}

current_prod_version() {
    local prod_link="$1/prod"
    if [[ -L "$prod_link" ]]; then
        basename "$(readlink "$prod_link")"
    else
        echo "(none)"
    fi
}

cmd_dev() {
    local dir="$1"
    info "Syncing repo/html/ -> dev/ (--delete, --checksum)"
    rsync -av --delete --checksum "$dir/repo/html/" "$dir/dev/"
    info "Done. Verify at dev environment."
}

cmd_prod() {
    local dir="$1"
    local tag
    tag=$(next_release_tag "$dir")
    info "Creating release $tag"
    mkdir -p "$dir/releases/$tag/html"
    rsync -av --checksum "$dir/repo/html/" "$dir/releases/$tag/html/"
    info "Swapping prod: $(current_prod_version "$dir") -> $tag"
    ln -s "releases/$tag" "$dir/prod.new"
    mv -T "$dir/prod.new" "$dir/prod"
    info "Done. Prod is now $tag."
}

cmd_rollback() {
    local dir="$1"
    local target="${2:-}"
    if [[ -z "$target" ]]; then
        local current prev=""
        current=$(current_prod_version "$dir")
        mapfile -t versions < <(ls "$dir/releases/" | sort)
        for v in "${versions[@]}"; do
            [[ "$v" == "$current" ]] && break
            prev="$v"
        done
        [[ -z "$prev" ]] && die "No earlier release found."
        target="$prev"
    fi
    [[ -d "$dir/releases/$target" ]] || die "Release '$target' not found."
    info "Rolling back: $(current_prod_version "$dir") -> $target"
    ln -s "releases/$target" "$dir/prod.new"
    mv -T "$dir/prod.new" "$dir/prod"
    info "Done. Prod is now $target."
}

cmd_status() {
    local dir="$1"
    local landing="$2"
    echo "Landing:  $landing"
    echo "Prod:     $(current_prod_version "$dir")"
    echo "Releases (newest first):"
    ls "$dir/releases/" | sort -r | while read -r v; do
        mark=""
        [[ "$(readlink "$dir/prod" 2>/dev/null)" == "releases/$v" ]] && mark=" <- current"
        echo "  $v$mark"
    done
}

# --- entrypoint ---

if [[ "${1:-}" == "--list" || "${1:-}" == "list" ]]; then
    echo "Available landings:"
    list_landings | while read -r l; do echo "  $l"; done
    exit 0
fi

[[ $# -lt 2 ]] && {
    echo "Usage: deploy.sh <landing|--list> <dev|prod|rollback [version]|status>"
    echo "Landings: $(list_landings | tr '\n' ' ')"
    exit 1
}

LANDING="$1"; COMMAND="$2"
LANDING_DIR="$PROJECTS_DIR/$LANDING"
[[ -d "$LANDING_DIR/repo/html" ]] || die "Missing repo/html/: $LANDING_DIR"
[[ -d "$LANDING_DIR/dev" ]]       || die "Missing dev/: $LANDING_DIR"
mkdir -p "$LANDING_DIR/releases"

case "$COMMAND" in
    dev)      cmd_dev      "$LANDING_DIR" ;;
    prod)     cmd_prod     "$LANDING_DIR" ;;
    rollback) cmd_rollback "$LANDING_DIR" "${3:-}" ;;
    status)   cmd_status   "$LANDING_DIR" "$LANDING" ;;
    *)        die "Unknown command. Use: dev, prod, rollback, status" ;;
esac
