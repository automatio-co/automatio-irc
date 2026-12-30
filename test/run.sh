#!/usr/bin/env bash
# Loads both scripts in a real WeeChat and a real irssi against a fake API.
set -u
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
fail=0
python3 "$root/test/fake.py" & fake=$!
trap 'kill $fake 2>/dev/null; tmux kill-server 2>/dev/null' EXIT
sed 's#https://automatio.ai/api/v1#http://127.0.0.1:8765/api/v1#' "$root/automatio.py" > "$work/automatio.py"
sed 's#https://automatio.ai/api/v1#http://127.0.0.1:8765/api/v1#' "$root/automatio.pl" > "$work/automatio.pl"

expect() { # file, text
  if grep -qF -- "$2" "$1"; then echo "ok: $2"; else echo "MISSING in $(basename "$1"): $2"; fail=1; fi
}

pane() { tmux capture-pane -p -J -t "$1" -S -500; }
type_line() { tmux send-keys -t "$1" -l -- "$2"; tmux send-keys -t "$1" Enter; sleep "${3:-2}"; }

echo "== WeeChat"
tmux new-session -d -s wc -x 200 -y 50 "weechat --dir $work/wc"
sleep 4
type_line wc "/python load $work/automatio.py"
type_line wc "/automatio search before-key"
type_line wc "/buffer automatio" 1
type_line wc "/secure set automatio_key bad-key"
type_line wc "/automatio search with-bad-key" 4
type_line wc "/secure set automatio_key good-key"
type_line wc "/automatio search cats" 4
type_line wc "/automatio read https://example.org" 4
type_line wc "/automatio do a thing" 15
type_line wc "/automatio search Žđšč ü 日本" 4
type_line wc "/automatio read https://example.org/Žđšč-ü-日本" 4
type_line wc "/buffer automatio" 1
pane wc > "$work/weechat.txt"
cat "$work/weechat.txt"
expect "$work/weechat.txt" "No key."
expect "$work/weechat.txt" "Automatio (401): Invalid API key"
expect "$work/weechat.txt" "Found 100% of cats [31mred"
expect "$work/weechat.txt" "page body of https://example.org"
expect "$work/weechat.txt" "TASK-DONE-é"
expect "$work/weechat.txt" "Searching: Žđšč ü 日本"
expect "$work/weechat.txt" "Found 100% of Žđšč ü 日本"
expect "$work/weechat.txt" "page body of https://example.org/Žđšč-ü-日本"
tmux kill-session -t wc

echo "== irssi"
tmux new-session -d -s ir -x 200 -y 50 "irssi --home=$work/ir"
sleep 4
type_line ir "/script load $work/automatio.pl"
type_line ir "/automatio search before-key"
type_line ir "/set automatio_key bad-key" 1
type_line ir "/automatio search with-bad-key" 4
type_line ir "/set automatio_key good-key" 1
type_line ir "/automatio search cats" 4
type_line ir "/automatio read https://example.org" 4
type_line ir "/automatio do a thing" 15
type_line ir "/automatio search Žđšč ü 日本" 4
type_line ir "/automatio read https://example.org/Žđšč-ü-日本" 4
pane ir > "$work/irssi.txt"
cat "$work/irssi.txt"
expect "$work/irssi.txt" "No key."
expect "$work/irssi.txt" "Automatio (401): Invalid API key"
expect "$work/irssi.txt" "Found 100% of cats [31mred"
expect "$work/irssi.txt" "page body of https://example.org"
expect "$work/irssi.txt" "TASK-DONE-é"
expect "$work/irssi.txt" "Searching: Žđšč ü 日本"
expect "$work/irssi.txt" "Found 100% of Žđšč ü 日本"
expect "$work/irssi.txt" "page body of https://example.org/Žđšč-ü-日本"
exit $fail
