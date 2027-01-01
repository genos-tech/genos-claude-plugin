#!/usr/bin/env bash
# Shared helpers for the Genos plugin hooks. Sourced by the hook scripts, never run on its own.
# Portable on purpose: macOS bash 3.2 and Linux, no jq, no secrets, no associative arrays. The only network
# call is genos_newer_release (the public release list, at most once a day).
#
# Every hook is a SUGGESTION. A hook here never blocks a tool call, never asks a question and never
# fails the session: each script ends with `exit 0` whatever happens. One thing goes further than a
# line of text: stop.sh may give Claude one more turn, once per session, when a record is missing.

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

# genos_emit_context <event> <text> [<message>]: print the JSON that adds <text> to Claude's context and,
# when given, shows <message> to the person. Neither may contain a double quote, backslash or raw newline:
# write \n for a line break.
genos_emit_context() {
    local msg=''
    [ -n "${3:-}" ] && msg="\"systemMessage\":\"$3\","
    printf '{%s"hookSpecificOutput":{"hookEventName":"%s","additionalContext":"%s"}}\n' "$msg" "$1" "$2"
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

# genos_plugin_root: the folder of the installed plugin.
genos_plugin_root() {
    printf '%s' "${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." 2>/dev/null && pwd)}"
}

# genos_rules_current_version: the rules version this plugin carries, read from its own rules template
# (the begin marker there). Empty when the template cannot be found.
genos_rules_current_version() {
    local root t
    root=$(genos_plugin_root)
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

# Plugin update notices (MIP-3124). State lives in the plugin's own data directory (CLAUDE_PLUGIN_DATA);
# without one (an older Claude Code, or a folder that cannot be written) both notices stay silent.
GENOS_RELEASE_URL=https://api.github.com/repos/genos-tech/genos-claude-plugin/releases/latest

# genos_is_version <text>: digits and dots only (1.2 to 1.2.3.4). Only such text is ever printed.
genos_is_version() {
    local re='^[0-9]{1,6}(\.[0-9]{1,6}){1,3}$'
    [[ $1 =~ $re ]]
}

# genos_version_gt <a> <b>: succeeds when version a is higher than b, part by part as numbers.
genos_version_gt() {
    local i x y
    local -a a b
    IFS=. read -r -a a <<<"$1"
    IFS=. read -r -a b <<<"$2"
    for i in 0 1 2 3; do
        x=${a[i]:-0}
        y=${b[i]:-0}
        ((10#$x > 10#$y)) && return 0
        ((10#$x < 10#$y)) && return 1
    done
    return 1
}

# genos_plugin_version: the version in this plugin's manifest, or nothing.
genos_plugin_version() {
    local v
    v=$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$(genos_plugin_root)/.claude-plugin/plugin.json" 2>/dev/null | head -n 1)
    genos_is_version "$v" && printf '%s' "$v"
}

# genos_data_dir: the plugin's data directory, created if needed; fails when there is none.
genos_data_dir() {
    [ -n "${CLAUDE_PLUGIN_DATA:-}" ] && mkdir -p "$CLAUDE_PLUGIN_DATA" 2>/dev/null && printf '%s' "$CLAUDE_PLUGIN_DATA"
}

# genos_skill_names: the skills this plugin carries, on one line.
genos_skill_names() {
    local d n out=''
    for d in "$(genos_plugin_root)"/skills/*/; do
        [ -f "$d/SKILL.md" ] || continue
        n=$(basename "$d")
        case "$n" in *[!a-z0-9-]*) continue ;; esac
        out="$out $n"
    done
    printf '%s' "${out# }"
}

# genos_updated_line: one line, once, after the plugin changed to a higher version, naming the skills that
# were not there before. Silent on the first run (nothing to compare with). The highest version seen is
# kept: a session that still runs an older copy (until /reload-plugins) says and changes nothing.
genos_updated_line() {
    local dir cur had='' known='' now s new=''
    cur=$(genos_plugin_version) && dir=$(genos_data_dir) || return 0
    { IFS= read -r had; IFS= read -r known; } 2>/dev/null <"$dir/seen"
    genos_is_version "$had" || had=''
    [ -n "$had" ] && ! genos_version_gt "$cur" "$had" && return 0
    now=$(genos_skill_names)
    # Remember first: when that fails, say nothing rather than say it at every session.
    { printf '%s\n%s\n' "$cur" "$now" >"$dir/seen"; } 2>/dev/null || return 0
    [ -n "$had" ] || return 0
    for s in $now; do
        case " $known " in *" $s "*) ;; *) new="$new, /genos:$s" ;; esac
    done
    [ -n "$new" ] && new=" New: ${new#, }."
    printf 'Genos plugin updated from %s to %s.%s' "$had" "$cur" "$new"
}

# genos_own_marketplace: succeeds when the plugin was installed from its own marketplace
# (.../<marketplace>/<plugin>/<version> = .../genos/genos/<version>). Anthropic's directory and other catalogs
# release on their own schedule, so a newer version on our release list is not one the person can install there.
genos_own_marketplace() {
    case "$(genos_plugin_root)" in */genos/genos/*) return 0 ;; esac
    return 1
}

# genos_newer_release: at most once a day, and only for a copy from our own marketplace, read the latest plugin
# version from the public release list and print one line when it is higher than the installed one. Only the address is requested: no Genos data, no
# account, no version of yours. Silent on every failure; a failed try also counts for the day. Not asked when
# Claude Code's nonessential traffic is turned off.
genos_newer_release() {
    local dir cur now last='' latest seen=''
    [ -z "${CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC:-}" ] || return 0
    genos_own_marketplace || return 0
    cur=$(genos_plugin_version) && dir=$(genos_data_dir) || return 0
    # A newer copy already ran here: compare with that one (this session still runs the older path).
    { IFS= read -r seen; } 2>/dev/null <"$dir/seen"
    genos_is_version "$seen" && genos_version_gt "$seen" "$cur" && cur=$seen
    command -v curl >/dev/null 2>&1 || return 0
    now=$(date +%s 2>/dev/null)
    case "$now" in '' | *[!0-9]*) return 0 ;; esac
    { IFS= read -r last; } 2>/dev/null <"$dir/update-check"
    case "$last" in '' | *[!0-9]*) last=0 ;; esac
    [ $((now - 10#$last)) -ge 0 ] && [ $((now - 10#$last)) -lt 86400 ] && return 0
    { printf '%s\n' "$now" >"$dir/update-check"; } 2>/dev/null || return 0
    # -q first: the person's curlrc is not read, so nothing of theirs is added to the request.
    latest=$(curl -q -fsS --max-time 1.5 -A genos-plugin "$GENOS_RELEASE_URL" 2>/dev/null | head -c 200000 |
        grep -Eo '"tag_name"[[:space:]]*:[[:space:]]*"v?[0-9.]+"' | head -n 1 |
        sed 's/.*"v\{0,1\}\([0-9.]*\)"$/\1/')
    genos_is_version "$latest" && genos_version_gt "$latest" "$cur" || return 0
    printf 'Genos plugin %s is available (you have %s). Update: /plugin -> Installed -> genos -> Update now (or turn on auto-update), then run /genos:sync.' "$latest" "$cur"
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

# Only a tool_use block is a call: a loaded tool schema also has "name":"mcp__...create_task".
# A tool call that changes something in Genos, by the verb its name starts with. Every write tool of the
# Genos server starts with one of these and no read tool does. A new write verb must be added here.
genos_write_verbs='create|update|add|edit|save|manage|assign|delete|remove|restore|comment_on|reply_to|resolve|approve|decline|favorite|set|tune|forget|run_my'
GENOS_RE_WRITE_CALL='"type"[[:space:]]*:[[:space:]]*"tool_use"[[:space:]]*,[[:space:]]*("id"[[:space:]]*:[[:space:]]*"[^"]*"[[:space:]]*,[[:space:]]*)?"name"[[:space:]]*:[[:space:]]*"mcp__[^"]*[Gg]enos[^"]*__('"$genos_write_verbs"')_[a-z0-9_]*"'

# A page written to disk (MIP-3407).
# `cat > page.html <<EOF` and `cat <<EOF > page.html`, in a command's JSON text: the one way to write a page from
# Bash that can be read from the command itself. The target is a plain path: no variable, no space.
genos_re_html_target='>[[:space:]]*(\\"|'\'')?[^][:space:]"'\''\\$`;|&<>()*?]+\.html?(\\"|'\'')?'
GENOS_RE_HTML_HEREDOC="${genos_re_start}"'cat[[:space:]]*('"$genos_re_html_target"'[[:space:]]*<<|<<-?[[:space:]]*[^[:space:]<>;|&]+[[:space:]]*'"$genos_re_html_target"')'

# genos_in_git_repo <folder>: succeeds when the folder or one above it holds .git (a folder, or a file in a
# worktree). It does not run git: on a Mac without the developer tools, git opens an install window.
genos_in_git_repo() {
    local d
    d=$(cd "$1" 2>/dev/null && pwd -P) || return 1
    while [ -n "$d" ]; do
        [ -e "$d/.git" ] && return 0
        d=${d%/*}
    done
    [ -e /.git ]
}

# genos_page_hint <file>: one line of context when the file is a whole HTML page outside a git repository (inside
# one it is source code). Once per file and session: the files already named are kept in a marker file, and when
# that cannot be written nothing is said rather than said again at every write.
genos_page_hint() {
    local file=$1 dir marker
    case "$file" in *.html | *.htm | *.HTML | *.HTM) ;; *) return 0 ;; esac
    [ -f "$file" ] && [ -r "$file" ] || return 0
    grep -Eiq '<!doctype html|<html|<body' "$file" 2>/dev/null || return 0
    case "$file" in */*) dir=${file%/*} ;; *) dir=. ;; esac
    dir=$(cd "${dir:-/}" 2>/dev/null && pwd -P) || return 0
    genos_in_git_repo "$dir" && return 0
    file="$dir/${file##*/}"
    marker=$(genos_marker pages)
    [ -n "$marker" ] || return 0
    grep -Fxq -- "$file" "$marker" 2>/dev/null && return 0
    { printf '%s\n' "$file" >>"$marker"; } 2>/dev/null || return 0
    genos_emit_context PostToolUse "Genos: if a person will open this page or work from it, save it with save_html_note and give them the Genos link, not the file path. Skip this if they asked for a file, if it is part of a code project, or if no Genos tools are available."
}
