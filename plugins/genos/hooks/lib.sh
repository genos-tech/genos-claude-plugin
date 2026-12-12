#!/usr/bin/env bash
# Shared helpers for the Genos plugin hooks. Sourced by the hook scripts, never run on its own.
# Portable on purpose: macOS bash 3.2 and Linux, no jq, no network, no secrets, no associative arrays.
#
# Every hook is a SUGGESTION. A hook here never blocks a tool call, never asks a question and never
# fails the session: each script ends with `exit 0` whatever happens.

# Turn every Genos hook off: GENOS_HOOKS=off (set it in your shell or in the "env" block of
# ~/.claude/settings.json). Anything else leaves them on.
genos_hooks_off() {
    case "${GENOS_HOOKS:-on}" in
        off | OFF | Off | 0 | false | no) return 0 ;;
    esac
    return 1
}

# Read the hook's JSON input (stdin) once, into HOOK_INPUT. Cap it: a tool result can be large.
genos_read_input() {
    HOOK_INPUT=$(head -c 200000 2>/dev/null || true)
}

# genos_json_string <key>: the first string value of "key" in HOOK_INPUT (no unescaping; ids and paths only).
genos_json_string() {
    printf '%s' "$HOOK_INPUT" | sed -n 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1
}

# genos_emit_context <event> <text>: print the JSON that adds <text> to Claude's context.
# <text> must contain no double quote, backslash or raw newline: write \n for a line break.
genos_emit_context() {
    printf '{"hookSpecificOutput":{"hookEventName":"%s","additionalContext":"%s"}}\n' "$1" "$2"
}

# A per-session marker file name, so a reminder is not repeated. Empty when there is no session id.
genos_marker() {
    local sid
    sid=$(genos_json_string session_id | tr -c 'A-Za-z0-9_-' '_')
    [ -n "$sid" ] || return 0
    printf '%s/genos-claude-hooks-%s.%s' "${TMPDIR:-/tmp}" "$sid" "$1"
}

# genos_rules_files: print the memory files Claude Code reads that may hold the Genos block, one per line.
genos_rules_files() {
    local cfg proj f
    cfg=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
    proj=${CLAUDE_PROJECT_DIR:-.}
    for f in "$cfg"/rules/genos*.md "$cfg/CLAUDE.md" "$proj/CLAUDE.md" "$proj"/.claude/rules/genos*.md "$proj/CLAUDE.local.md"; do
        [ -f "$f" ] && printf '%s\n' "$f"
    done
    return 0
}

# genos_rules_installed: succeeds when a Genos rules block (marker "genos-rules:begin", written by
# /genos:setup or /genos:sync) is in one of the memory files Claude Code reads. Local files only, no network.
genos_rules_installed() {
    local f
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        grep -q -F 'genos-rules:begin' "$f" 2>/dev/null && return 0
    done <<EOF
$(genos_rules_files)
EOF
    return 1
}

# genos_rules_installed_version: the number N of the first "genos-rules:begin vN" found (empty when the marker
# has no version, which counts as old).
genos_rules_installed_version() {
    local f v
    while IFS= read -r f; do
        [ -n "$f" ] || continue
        grep -q -F 'genos-rules:begin' "$f" 2>/dev/null || continue
        v=$(sed -n 's/.*genos-rules:begin v\([0-9][0-9]*\).*/\1/p' "$f" 2>/dev/null | head -n 1)
        printf '%s' "$v"
        return 0
    done <<EOF
$(genos_rules_files)
EOF
    return 0
}

# genos_rules_current_version: the rules version this plugin carries, read from its own rules template
# (the begin marker there). Empty when the template cannot be found.
genos_rules_current_version() {
    local root t
    root=${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." 2>/dev/null && pwd)}
    t="$root/skills/setup/references/rules-template.md"
    [ -f "$t" ] || return 0
    sed -n 's/.*genos-rules:begin v\([0-9][0-9]*\).*/\1/p' "$t" 2>/dev/null | head -n 1
}

# genos_rules_outdated: succeeds when a block is installed and its version is lower than the plugin's
# (or has no version). Fails when current, newer, or the plugin's version is unknown: never a false alarm.
genos_rules_outdated() {
    local have cur
    cur=$(genos_rules_current_version)
    [ -n "$cur" ] || return 1
    have=$(genos_rules_installed_version)
    [ -z "$have" ] && return 0
    [ "$have" -lt "$cur" ] 2>/dev/null
}

# Where a command starts: the beginning, after ; & | ( or a new line (`\n` in the JSON text), then any
# VAR=value or wrapper words. So `echo "gh pr create"` is not a match, `cd x && git commit` is.
# Match these against a command's own text (its JSON string value), never a whole hook input or line.
genos_re_start='(^|[;&|(]|\\n)[[:space:]]*(([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*|then|do|else|time|sudo|env|command|timeout[[:space:]]+[0-9]+[smh]?)[[:space:]]+)*'
GENOS_RE_PR_CREATE="${genos_re_start}"'gh[[:space:]]+pr[[:space:]]+create'
# `git commit`, `git -C dir commit`; not `git commit-tree`.
GENOS_RE_COMMIT="${genos_re_start}"'git[[:space:]]+(-[cC][[:space:]]+[^[:space:]]+[[:space:]]+)*commit([^-[:alnum:]_]|$)'

# genos_commands: reads JSON text on stdin and prints the value of every "command" key, one per line
# (no unescaping). A quote inside another JSON string is escaped, so this matches the key only.
genos_commands() {
    grep -Eo '"command"[[:space:]]*:[[:space:]]*"([^"\\]|\\.)*"' |
        sed 's/^"command"[[:space:]]*:[[:space:]]*"//; s/"$//'
}
