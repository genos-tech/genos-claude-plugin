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

# genos_rules_installed: succeeds when a Genos rules block (marker "genos-rules:begin", written by
# /genos:setup) is in one of the memory files Claude Code reads. Local files only, no network.
genos_rules_installed() {
    local cfg proj f
    cfg=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
    proj=${CLAUDE_PROJECT_DIR:-.}
    for f in "$cfg"/rules/genos*.md "$cfg/CLAUDE.md" "$proj/CLAUDE.md" "$proj"/.claude/rules/genos*.md "$proj/CLAUDE.local.md"; do
        [ -f "$f" ] || continue
        grep -q -F 'genos-rules:begin' "$f" 2>/dev/null && return 0
    done
    return 1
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
