#!/bin/sh
# Emits one typed record per line for the launcher to group:
#   F|size|mtime|path            a file
#   D|size|mtime|path            a directory
#   S|name|windows|attached|path|activity   a tmux session
#   W|session|index|name|active             a window in that session
q=$1
[ -n "$q" ] || exit 0

# The launcher stops a superseded search by SIGTERMing this shell alone, which
# left fd crawling $HOME. A shell only runs traps between commands, so each fd
# pipeline runs in the background while the shell waits, and the trap stops
# fd (jobs -p lists a pipeline by its first process) before exiting.
# shellcheck disable=SC2046 # one pid per word
trap 'kill $(jobs -p) 2>/dev/null; exit 143' TERM

# fd's --exec-batch can't be combined with --max-results, so the matches go
# through xargs to one stat call. --format '{}' leaves off the trailing slash
# fd prints after directories, which would end up in stat's %n.
if command -v fd >/dev/null 2>&1; then
    fd --fixed-strings --type f --max-results 25 --format '{}' -0 \
        --exclude .git --exclude node_modules --exclude .cache \
        -- "$q" "$HOME" 2>/dev/null \
        | xargs -0r stat -c "F|%s|%Y|%n" 2>/dev/null &
    wait
    fd --fixed-strings --type d --max-results 15 --format '{}' -0 \
        --exclude .git --exclude node_modules --exclude .cache \
        -- "$q" "$HOME" 2>/dev/null \
        | xargs -0r stat -c "D|%s|%Y|%n" 2>/dev/null &
    wait
fi

if command -v tmux >/dev/null 2>&1; then
    tmux list-sessions -F \
        "S|#{session_name}|#{session_windows}|#{session_attached}|#{session_path}|#{session_activity}" \
        2>/dev/null
    tmux list-windows -a -F \
        "W|#{session_name}|#{window_index}|#{window_name}|#{window_active}" \
        2>/dev/null
fi
