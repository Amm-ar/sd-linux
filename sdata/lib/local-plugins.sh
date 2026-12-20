# shellcheck shell=bash
# Plugins this repo carries itself (plugins/<id>). They win over a hub item of the same id, so the hub neither fetches
# nor updates it.

_local_plugins_dir() { printf '%s' "${XDG_DATA_HOME:-$HOME/.local/share}/inir/plugins"; }

local_plugins_list() {
    local manifest
    for manifest in "${REPO_ROOT:-.}"/plugins/*/plugin.json; do
        [[ -f "$manifest" ]] && basename "$(dirname "$manifest")"
    done
    return 0
}

# Takes ids, one per line, and drops the ones the repo carries and the families it leaves out (plugins/removed.txt).
local_plugins_filter() {
    local own
    own="$(local_plugins_list; cat -- "${REPO_ROOT:-.}/plugins/removed.txt" 2>/dev/null || true)"
    if [[ -n "$own" ]]; then grep -vxF -- "$own" || true; else cat; fi
}

# Forget the hub's record of an id the repo carries, so a hub update leaves it alone. Runs before the hub plans anything:
# the plan holds a checksum of this file.
local_plugins_claim() {
    local registry="${XDG_STATE_HOME:-$HOME/.local/state}/inir/hub/installed.json" ids tmp
    [[ -f "$registry" ]] || return 0
    ids="$(local_plugins_list | jq -Rn '[inputs]')" || return 1
    jq -e --argjson ids "$ids" '[.items // {} | keys[] | select(IN($ids[]))] | length > 0' "$registry" >/dev/null || return 0
    tmp="$(mktemp "${registry}.XXXXXX")" || return 1
    if jq --argjson ids "$ids" '.items |= with_entries(select(.key | IN($ids[]) | not))' "$registry" >"$tmp"; then
        mv -f -- "$tmp" "$registry"
    else
        rm -f -- "$tmp"; return 1
    fi
}

# local_plugins_install RUNTIME: copy them beside the old ones, then switch, and link each into the runtime.
local_plugins_install() {
    local runtime="$1" dest id provides link failed=0
    dest="$(_local_plugins_dir)"
    mkdir -p "$dest" || return 1
    while IFS= read -r id; do
        [[ -n "$id" ]] || continue
        rm -rf -- "${dest:?}/.$id.new" "${dest:?}/.$id.old"
        if ! cp -r -- "$REPO_ROOT/plugins/$id" "$dest/.$id.new"; then failed=1; continue; fi
        [[ ! -e "$dest/$id" && ! -L "$dest/$id" ]] || mv -- "$dest/$id" "$dest/.$id.old"
        if ! mv -- "$dest/.$id.new" "$dest/$id"; then
            [[ ! -e "$dest/.$id.old" ]] || mv -- "$dest/.$id.old" "$dest/$id"
            failed=1; continue
        fi
        rm -rf -- "${dest:?}/.$id.old"
        provides="$(jq -r '.provides // empty' "$dest/$id/plugin.json")"
        [[ "$provides" =~ ^modules/[A-Za-z0-9_-]+$ ]] || provides="modules/$id"
        link="$runtime/$provides"
        if [[ -e "$link" && ! -L "$link" ]]; then
            log_warning "$link is a folder, so the $id plugin was not linked"
            failed=1; continue
        fi
        ln -sfn -- "$dest/$id" "$link" || failed=1
    done < <(local_plugins_list)
    messages_entry_install || failed=1
    rescue_install || failed=1
    return "$failed"
}

# The launcher entry of the messages window, on machines with a mobile modem.
messages_entry_install() {
    compgen -G "/sys/class/wwan/wwan*" >/dev/null || return 0
    install -Dm644 "$REPO_ROOT/assets/applications/inir-messages.desktop" \
        "${XDG_DATA_HOME:-$HOME/.local/share}/applications/inir-messages.desktop"
}

# What puts the last working version back when the shell can't start (scripts/inir-last-good).
rescue_install() {
    local units="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
    install -Dm644 "$REPO_ROOT/assets/systemd/inir-rescue.service" "$units/inir-rescue.service" &&
        install -Dm644 "$REPO_ROOT/assets/systemd/inir-rescue.conf" "$units/inir.service.d/rescue.conf" || return 1
    systemctl --user daemon-reload >/dev/null 2>&1 || true
}
