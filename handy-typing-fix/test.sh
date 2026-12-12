#!/usr/bin/env bash
# Types a sample sentence into a throwaway Konsole window exactly the way Handy
# does (`ydotool type -- <text>`) and checks that nothing was dropped.
# Don't touch the keyboard/mouse for the few seconds it runs.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=settings.sh
source "$HERE/settings.sh"

DEFAULT_SAMPLE='Yo, my Handy app works? I Can See EVERY Capital: A-Z & 0-9 (100%)! "Quotes" it'"'"'s ~@#$^*_+{}|<>'
SAMPLE="${1:-$DEFAULT_SAMPLE}"

for tool in konsole qdbus6 journalctl; do
    command -v "$tool" >/dev/null || { echo "error: $tool not found" >&2; exit 1; }
done
[[ -x "$WRAPPER" ]] || { echo "error: $WRAPPER missing; run ./install.sh first" >&2; exit 1; }

out="$(mktemp)"
trap 'rm -f "$out"' EXIT

# Runs JavaScript inside KWin and prints what it logged as "<TAG>:<value>".
kwin_eval() {
    local tag="HTF${$}x${RANDOM}" js id since result=""
    js="$(mktemp --suffix=.js)"
    printf 'const TAG = "%s";\n%s\n' "$tag" "$1" > "$js"
    since="$(date '+%Y-%m-%d %H:%M:%S')"
    id="$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$js" "$tag")"
    qdbus6 org.kde.KWin "/Scripting/Script$id" org.kde.kwin.Script.run >/dev/null
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript "$tag" >/dev/null
    rm -f "$js"
    for _ in {1..20}; do
        result="$(journalctl --user --since "$since" --no-pager -o cat | sed -n "s/.*$tag://p" | tail -1)"
        [[ -n "$result" ]] && break
        sleep 0.1
    done
    printf '%s' "$result"
}

# Focuses the test window (matched by PID) and reports whether it has focus.
focus_test_window() {
    kwin_eval "
const w = workspace.windowList().find(c => c.pid === $1);
if (w && workspace.activeWindow !== w) workspace.activeWindow = w;
console.info(TAG + ':' + (!w ? 'missing' : workspace.activeWindow === w ? 'active' : 'inactive'));"
}

konsole --separate --hide-menubar --hide-tabbar -e bash -c '
    echo "Handy typing test - please do not type; this window closes itself."
    IFS= read -r -t 30 line
    printf "%s" "$line" > "$1"' _ "$out" >/dev/null 2>&1 &
term_pid=$!

state=""
for _ in {1..30}; do
    state="$(focus_test_window "$term_pid")"
    [[ "$state" == active ]] && break
    sleep 0.2
done
if [[ "$state" != active ]]; then
    kill "$term_pid" 2>/dev/null || true
    echo "error: could not focus the test window ($state); nothing was typed" >&2
    exit 1
fi

sleep 0.5
[[ "$(focus_test_window "$term_pid")" == active ]] || {
    kill "$term_pid" 2>/dev/null || true
    echo "error: focus moved away before typing; nothing was typed" >&2
    exit 1
}

start=$(date +%s%N)
"$WRAPPER" type -- "$SAMPLE"
elapsed_ms=$(( ($(date +%s%N) - start) / 1000000 ))
"$WRAPPER" key 28:1 28:0 >/dev/null # Enter

for _ in {1..50}; do kill -0 "$term_pid" 2>/dev/null || break; sleep 0.1; done
kill "$term_pid" 2>/dev/null || true
got="$(cat "$out")"

echo "expected: $SAMPLE"
echo "got:      $got"
if [[ "$got" == "$SAMPLE" ]]; then
    echo "PASS (${#SAMPLE} chars typed in ${elapsed_ms} ms)"
else
    echo "FAIL - if only some characters are missing/out of order, raise KEY_DELAY_MS in settings.sh and re-run install.sh"
    exit 1
fi
