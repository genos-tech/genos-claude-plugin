#!/usr/bin/env bash
# PostToolUse on Bash: after a git commit or a gh pr create, suggest linking the work to its Genos task; after a
# `cat > page.html <<EOF`, suggest saving the page in Genos (as post-write.sh does for the Write tool).
# Suggestion only: one line of context, exits 0 always, and says nothing for any other command.
. "$(dirname "$0")/lib.sh" 2>/dev/null || exit 0
genos_hooks_off && exit 0
genos_read_input

# Only the command is read (tool_input.command), never the output: a `cat` of a file that mentions
# `gh pr create` opened no PR. A quote inside another JSON string is escaped, so this matches the key only.
command=$(printf '%s' "$HOOK_INPUT" | genos_commands | head -n 1)

# `git commit`, `git -C dir commit`, `gh pr create`.
if printf '%s' "$command" | grep -Eq "$GENOS_RE_PR_CREATE"; then
    genos_emit_context PostToolUse "Genos: if this PR belongs to a Genos task, link it with add_task_delivery (task id plus the PR url) and put the PR link in the task comment. Skip this if no Genos tools are available."
elif printf '%s' "$command" | grep -Eq "$GENOS_RE_COMMIT"; then
    genos_emit_context PostToolUse "Genos: if this commit belongs to a Genos task, mention its id (for example MIP-123) in the branch or PR title so the task links itself, or use add_task_delivery. Skip this if no Genos tools are available."
else
    # A page written by a script, by curl or to a path in a variable is not seen: the command does not say which
    # file it wrote. The file must be under a minute old, so a command that only mentions an older page is silent.
    case "$command" in *.htm*) ;; *) exit 0 ;; esac
    page=$(printf '%s' "$command" | grep -Eo "$GENOS_RE_HTML_HEREDOC" | head -n 1 | grep -Eo "$genos_re_html_target" |
        sed -E 's/^>[[:space:]]*//; s/\\"//g' | tr -d "'")
    case "$page" in "~/"*) page=$HOME/${page#"~/"} ;; esac
    [ -n "$page" ] && [ -n "$(find "$page" -prune -mmin -1 2>/dev/null)" ] && genos_page_hint "$page"
fi
exit 0
