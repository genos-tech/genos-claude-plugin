#!/usr/bin/env bash
# Stop, two things. Neither blocks a tool call or reports a failure, and both stay silent when stop_hook_active is set (a stop
# hook already forced a continuation), so they cannot loop.
# 1. Once per session, give Claude one more turn when the record is missing: a file change or commit
#    that is not written in Genos, or a task this session set to WIP that still reads so. Only for a
#    person who installed the Genos rules, with a Genos connection that can write (MIP-4222).
# 2. Otherwise, when the session wrote to Genos or made commits, remind the person (once per new piece of
#    work) to leave the completion comment and keep statuses true.
. "$(dirname "$0")/lib.sh" 2>/dev/null || exit 0
genos_hooks_off && exit 0
genos_read_input
# Only ASCII is looked for, and a long transcript is searched many times faster byte by byte.
export LC_ALL=C

# Another stop hook already kept Claude going: do nothing, never loop.
printf '%s' "$HOOK_INPUT" | grep -Eq '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && exit 0

transcript=$(genos_json_string transcript_path)
[ -n "$transcript" ] && [ -r "$transcript" ] || exit 0

# A subagent's calls are not in the main transcript: each has its own file in <session>/subagents/ (a
# workflow's agents one folder deeper). Its commits and Genos writes are this session's work too.
# An `api-request-blob` entry repeats earlier calls later in the file, so it is left out.
genos_own_lines() { grep -v '^{"type":"api-request-blob"'; }
genos_session_lines() {
    local subagents=${transcript%.jsonl}/subagents
    {
        cat "$transcript" 2>/dev/null
        [ -d "$subagents" ] && find "$subagents" -type f -name 'agent-*.jsonl' -exec cat {} + 2>/dev/null
    } | genos_own_lines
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

# The extra turn is decided from these lines only: tool calls, failed calls, the answers that name a new
# task, and the list of tools.
genos_telling_lines() {
    grep -E '"type"[[:space:]]*:[[:space:]]*"(tool_use|deferred_tools_delta)"|"is_error"[[:space:]]*:[[:space:]]*true|display_id'
}

# Leaves out the calls that failed or were refused: their ids are in $failed.
genos_drop_failed() {
    FAILED="$failed" awk '
        BEGIN { n = split(ENVIRON["FAILED"], ids, "\n"); for (i = 1; i <= n; i++) if (ids[i] != "") bad[ids[i]] = 1 }
        match($0, /"type"[[:space:]]*:[[:space:]]*"tool_use"[[:space:]]*,[[:space:]]*"id"[[:space:]]*:[[:space:]]*"[^"]*"/) {
            id = substr($0, RSTART, RLENGTH); sub(/"$/, "", id); sub(/.*"/, "", id); if (id in bad) next
        }
        { print }'
}

# Reads transcript lines and prints a line for each that wrote a file with an edit tool. Claude's own notes
# do not count: the memory and settings folder, and the session's scratch folder.
genos_edits() {
    local cfg=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
    grep -E '"type"[[:space:]]*:[[:space:]]*"tool_use"[^{}]*"name"[[:space:]]*:[[:space:]]*"(Edit|Write|NotebookEdit)"' |
        CFG="${cfg%/}/" awk '
            match($0, /"(file_path|notebook_path)"[[:space:]]*:[[:space:]]*"[^"]*"/) {
                path = substr($0, RSTART, RLENGTH); sub(/^[^:]*:[[:space:]]*"/, "", path); sub(/"$/, "", path)
                if (index(path, ENVIRON["CFG"]) != 1 && path !~ /^(\/private)?\/tmp\/claude-/) print "edit"
            }'
}

# Succeeds when a file change or a commit is not written in Genos: the session wrote nothing there, or
# a change came after its last write. The order is read from the main transcript only (a subagent's
# calls are in their own files, with no place in it).
genos_unrecorded_change() {
    if ! printf '%s\n' "$calls" | grep -Eq "$GENOS_RE_WRITE_CALL"; then
        [ "$work" -gt 0 ] || [ -n "$(printf '%s\n' "$calls" | genos_edits | head -n 1)" ]
        return
    fi
    local main after
    main=$(genos_own_lines <"$transcript" | genos_telling_lines | genos_drop_failed)
    after=$(printf '%s\n' "$main" | grep -nE "$GENOS_RE_WRITE_CALL" | tail -n 1 | cut -d: -f1)
    [ -n "$after" ] || return 1
    after=$((after + 1))
    [ -n "$(printf '%s\n' "$main" | tail -n +"$after" | genos_edits | head -n 1)" ] && return 0
    printf '%s\n' "$main" | tail -n +"$after" | grep -E '"name"[[:space:]]*:[[:space:]]*"Bash"' |
        genos_commands | grep -Eq "$GENOS_RE_PR_CREATE|$GENOS_RE_COMMIT"
}

# Succeeds when a task still has WIP as the last status this session set on it. Only the status WIP is
# read, not a project's own name for it. A task is named in an update by either of the two ids its
# create call answered with.
genos_left_in_progress() {
    printf '%s\n' "$calls" | WRITE="$GENOS_RE_WRITE_CALL" awk '
        function text(s, key,    v) {
            if (!match(s, "\"" key "\"[[:space:]]*:[[:space:]]*\"[^\"]*\"")) return ""
            v = substr(s, RSTART, RLENGTH); sub(/"$/, "", v); sub(/.*"/, "", v); return v
        }
        function put(key, status, when) {
            sub(/.*\//, "", key); if (key == "" || status == "") return
            if (key in alias) key = alias[key]
            if (key in at && when < at[key]) return
            st[key] = toupper(status); at[key] = when; order[key] = ++seq
            if (st[key] != "WIP") moved = seq
        }
        $0 ~ ENVIRON["WRITE"] {
            when = ""
            if (match($0, /.*"timestamp"[[:space:]]*:[[:space:]]*"/)) { when = substr($0, RLENGTH + 1); sub(/".*/, "", when) }
            line = $0; sub(/"wireToolInputs".*/, "", line)
            if (!match(line, /"type"[[:space:]]*:[[:space:]]*"tool_use"[[:space:]]*,[[:space:]]*"id"[[:space:]]*:[[:space:]]*"[^"]*"/)) next
            id = substr(line, RSTART, RLENGTH); sub(/"$/, "", id); sub(/.*"/, "", id)
            if (seen[id]++) next
            if (line ~ /__create_task"/) {
                if (toupper(text(line, "status")) == "WIP") { unnamed[id] = 1; put(id, "WIP", when) }
            } else if (line ~ /__update_tasks_bulk"/) {
                n = split(line, part, /[}][[:space:]]*,[[:space:]]*[{]/)
                for (i = 1; i <= n; i++) put(text(part[i], "task_id"), text(part[i], "status"), when)
            } else if (line ~ /__update_task"/) put(text(line, "task_id"), text(line, "status"), when)
            next
        }
        {
            for (id in unnamed) {
                if (!index($0, "\"tool_use_id\":\"" id "\"")) continue
                if (match($0, /task_id[\\": ]*[0-9]+/)) { n = substr($0, RSTART, RLENGTH); sub(/.*[^0-9]/, "", n); alias[n] = id }
                if (match($0, /display_id[\\": ]*[A-Za-z][A-Za-z0-9]*-[0-9]+/)) {
                    d = substr($0, RSTART, RLENGTH); sub(/^display_id[\\": ]*/, "", d); alias[d] = id
                }
                if (n != "" || d != "") delete unnamed[id]
                n = ""; d = ""
            }
        }
        END {
            # A new task whose id could not be read: any later move away from WIP may have been its own.
            for (id in unnamed) if (id in st && moved > order[id]) delete st[id]
            for (key in st) if (st[key] == "WIP") exit 0
            exit 1
        }'
}

# The one extra turn. The marker must be writable first: without it, once could not be promised.
nudge=$(genos_marker nudge)
if [ -n "$nudge" ] && [ ! -f "$nudge" ] && genos_rules_installed; then
    lines=$(genos_session_lines | genos_telling_lines)
    failed=$(printf '%s\n' "$lines" | grep -E '"is_error"[[:space:]]*:[[:space:]]*true' |
        grep -Eo '"tool_use_id"[[:space:]]*:[[:space:]]*"[^"]*"' | sed 's/"$//; s/.*"//')
    calls=$(printf '%s\n' "$lines" | genos_drop_failed)
    reason=''
    # A connection that can write: the tool list names a write tool, or one was called. Text that only
    # mentions such a name does not count.
    if printf '%s\n' "$calls" | grep -E '"type"[[:space:]]*:[[:space:]]*"deferred_tools_delta"' |
        grep -Eq 'mcp__[^"]*[Gg]enos[^"]*__(create|update)_task' ||
        printf '%s\n' "$calls" | grep -Eq "$GENOS_RE_WRITE_CALL"; then
        if genos_unrecorded_change; then
            reason='Genos: a file change or commit of this session is not written in Genos, and a one-line fix counts too. Record it now: on its own task (a correction reopens the same one) or a new one, with their words, what changed, how you checked it and what is left; set it Closed if done, or Pending if it waits for them. Only a throwaway they will not keep needs nothing: then say so in one line. This is asked once per session.'
        elif genos_left_in_progress; then
            reason='Genos: a task this session set to WIP may still read as in progress. If its work is finished or waits for the person, set it now with a reason: Closed if done, Pending if it waits for them. If you are still working on it or it is right as it is, say so in one line and stop. This is asked once per session.'
        fi
    fi
    if [ -n "$reason" ] && { : >"$nudge"; } 2>/dev/null; then
        # Non-error feedback: it continues the turn and reads as "Stop hook says", not as a hook that failed.
        printf '{"hookSpecificOutput":{"hookEventName":"Stop","additionalContext":"%s"}}\n' "$reason"
        exit 0
    fi
fi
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
