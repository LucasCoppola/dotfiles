#!/usr/bin/env bash
# Print a compact digest of a pi session transcript for learn-taste:
# every user message in full, assistant text truncated, and the files the agent edited.
# Reads the whole JSONL on disk, so it covers turns that compaction removed from context.
# Usage: session-digest.sh [session.jsonl ...]   (default: $PI_SESSION_FILE)
set -euo pipefail

if [ "$#" -eq 0 ]; then
    if [ -z "${PI_SESSION_FILE:-}" ]; then
        echo "session-digest: no file given and PI_SESSION_FILE is unset" >&2
        exit 1
    fi
    set -- "$PI_SESSION_FILE"
fi

for session in "$@"; do
    echo "=== $session"
    jq -r '
      select(.type == "message") | .message as $m
      | if $m.role == "user" then
          "USER: " + ([$m.content[]? | select(.type == "text").text] | join(" "))
        elif $m.role == "assistant" then
          ( [$m.content[]? | select(.type == "text").text] | join(" ")
            | if . == "" then empty else "AGENT: " + .[0:300] end ),
          ( $m.content[]? | select(.type == "toolCall" and (.name == "edit" or .name == "write"))
            | "EDIT: " + .arguments.path )
        else empty end
    ' "$session"
done
