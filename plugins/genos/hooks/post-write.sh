#!/usr/bin/env bash
# PostToolUse on Write: after a whole HTML page is written outside a git repository, suggest saving it in Genos.
# Suggestion only: one line of context, once per file and session, exits 0 always.
. "$(dirname "$0")/lib.sh" 2>/dev/null || exit 0
genos_hooks_off && exit 0
genos_read_input
export LC_ALL=C # a long page is cut at a byte, and the macOS sed refuses half a character

# tool_input.file_path. A quote inside the page's text is escaped, so this matches the key only.
genos_page_hint "$(genos_json_string file_path)"
exit 0
