#!/usr/bin/env bash
# Names THIS Claude Code window to Genos, so that two windows on one sign-in see each other on a
# task and neither is told about itself (MIP-4240). Claude Code sends no session id of its own.
#
# Claude Code runs it each time it connects to Genos (`headersHelper` in .mcp.json) and adds the
# JSON printed here as HTTP headers. It prints X-Genos-Session only, never Authorization: your
# sign-in is not touched.
#
# The value is a checksum of the Claude Code process's id and start time (and, on Linux, the boot
# id): the same each time one window connects, different between windows, and it says nothing
# about you. Where these cannot be read (native Windows) it prints {} and Genos behaves as before.

nothing() { echo '{}'; exit 0; }

# The Claude Code process is the nearest parent that is not a shell: Claude Code starts this script
# through a short-lived `sh`, whose id is new at every connection.
pid=$PPID
while :; do
    [ "$pid" -gt 1 ] 2> /dev/null || nothing
    if [ -r "/proc/$pid/stat" ]; then # Linux: "pid (name) state parent ... start-ticks ..."
        stat=$(< "/proc/$pid/stat") 2> /dev/null || nothing
        name=${stat#*\(}
        name=${name%)*}
        read -r -a field <<< "${stat##*) }"
        parent=${field[1]-}
        start=${field[19]-}
    else # macOS
        read -r parent name <<< "$(ps -o ppid=,comm= -p "$pid" 2> /dev/null)"
        start=$(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$pid" 2> /dev/null)
    fi
    # No name read: stop. The shell's own id would give this window a new name at every connection.
    [ -n "$name" ] || nothing
    name=${name##*/}
    case ${name#-} in
        sh | bash | dash | zsh | ksh | ash | fish) pid=$parent ;;
        *) break ;;
    esac
done
[ -n "$start" ] || nothing

boot=
[ -r /proc/sys/kernel/random/boot_id ] && boot=$(< /proc/sys/kernel/random/boot_id)

read -r sum length <<< "$(printf '%s %s %s' "$boot" "$pid" "$start" | cksum 2> /dev/null)"
[ -n "$sum" ] || nothing
printf '{"X-Genos-Session":"%s-%s"}\n' "$sum" "$length"
