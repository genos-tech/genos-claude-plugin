#!/usr/bin/env bash
# SessionStart: add a short note to Claude's context so Genos is used without anyone calling a skill.
# It only injects instructions. A hook cannot use the Genos sign-in, so it reads no Genos data.
# Suggestion only: exits 0 always.
. "$(dirname "$0")/lib.sh" 2>/dev/null || exit 0
genos_hooks_off && exit 0
genos_read_input

# Lines for the person (not for Claude): what an update brought, and a newer release (MIP-3124).
notice=$(genos_updated_line)
newer=$(genos_newer_release)
if [ -n "$newer" ]; then
    notice="${notice:+$notice\\n}$newer"
fi

# Once /genos:setup (or /genos:sync) has written the rules block to a memory file, Claude already has these rules: do not repeat
# them. One line stays, because Genos tools that are only listed by name were read as not connected (MIP-2668).
if genos_rules_installed; then
    line="Genos tools may be listed only by name (deferred); load them (ToolSearch) before deciding Genos is not connected, and when given work, start from its Genos task."
    if genos_rules_outdated; then
        # The block is older than this plugin's rules: say so, in one extra line.
        v=$(genos_plugin_version)
        line="$line\\nGenos rules are out of date: tell the user once to run /genos:sync${v:+ (plugin $v)}."
    fi
    genos_emit_context SessionStart "$line" "$notice"
    exit 0
fi

# Whether the Genos connector is signed in cannot be checked from a hook, so the text is conditional:
# Claude sees its own tool list and stays silent when no Genos tools are there.
genos_emit_context SessionStart "Note from the Genos plugin the user installed: when Genos tools are available in this session (tool names contain Genos), the user wants them used without having to ask; when they are not available, Genos can be ignored.\nThe user starts work from get_my_briefing (or get_task for a task they name), and keeps tasks, plans, decisions (a note titled Decision: ...), progress and a completion comment in Genos, with what is created organized under a parent and blockers. Recording their own new work needs no yes: say in one line what was recorded. A task set Pending or Blocked, or left unfinished, gets a comment saying why, who does what, by when and what happens next.\nThis is a preference, not a rule: it never blocks the user or the work.\nThe Genos rules are not in the user memory yet: suggest once that they run /genos:setup." "$notice"
exit 0
