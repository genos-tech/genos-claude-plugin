#!/usr/bin/env bash
# Stop: when the session wrote to Genos or made commits, remind (once per new piece of work) to leave
# the completion comment and keep statuses true. A reminder only: it never blocks the stop, and it stays
# silent when stop_hook_active is set (a stop hook already forced a continuation), so it cannot loop.
. "$(dirname "$0")/lib.sh" 2>/dev/null || exit 0
genos_hooks_off && exit 0
genos_read_input

# Another stop hook already kept Claude going: do nothing, never loop.
printf '%s' "$HOOK_INPUT" | grep -Eq '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && exit 0

transcript=$(genos_json_string transcript_path)
[ -n "$transcript" ] && [ -r "$transcript" ] || exit 0

# A subagent's calls are not in the main transcript: each has its own file in <session>/subagents/ (a
# workflow's agents one folder deeper). Its commits and Genos writes are this session's work too.
genos_session_lines() {
    cat "$transcript" 2>/dev/null
    local subagents=${transcript%.jsonl}/subagents
    [ -d "$subagents" ] && find "$subagents" -type f -name 'agent-*.jsonl' -exec cat {} + 2>/dev/null
}

# Work done so far, counted from the transcripts' tool calls: commits and PR creations, and Genos writes.
# A read (get_*, list_*, search_*, run_skill) is not work: a catch-up leaves nothing to comment on.
# Only a Bash call's command is read, and only where it runs something: `grep "git commit" .` or a
# description that mentions it is not work.
work=$(genos_session_lines | grep -E '"name"[[:space:]]*:[[:space:]]*"Bash"' |
    genos_commands | grep -Ec "$GENOS_RE_PR_CREATE|$GENOS_RE_COMMIT" || true)
genos=$(genos_session_lines | grep -Ec "$GENOS_RE_WRITE_CALL" || true)
work=${work:-0}
genos=${genos:-0}
total=$((work + genos))
[ "$total" -gt 0 ] || exit 0

# Say it once for each new piece of work: remember how much work the last reminder covered.
marker=$(genos_marker stop)
if [ -n "$marker" ]; then
    if [ -f "$marker" ]; then
        seen=$(cat "$marker" 2>/dev/null)
        case "$seen" in '' | *[!0-9]*) seen=0 ;; esac
        [ "$work" -gt "$seen" ] || exit 0
    fi
    printf '%s' "$work" > "$marker" 2>/dev/null || true
fi

printf '%s\n' '{"systemMessage":"Genos: before you finish, leave a completion comment on the task (ready or not, what is done, what is left) and set its status to match the real state."}'
exit 0
