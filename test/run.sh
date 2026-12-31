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
tmux kill-session -t ir

# A charset that is not UTF-8, and one irssi accepts but Perl's Encode does not know.
# The query goes in as bytes through /script exec, the answer is read from the window log.
charset_case() { # charset, query bytes as a Perl string
  echo "== irssi with term_charset $1"
  tmux new-session -d -s cs -x 200 -y 50 "irssi --home=$work/ir-$1"
  sleep 4
  type_line cs "/window log on $work/$1.log" 1
  type_line cs "/set term_charset $1" 1
  type_line cs "/set term_charset" 1
  type_line cs "/script load $work/automatio.pl"
  type_line cs "/set automatio_key good-key" 1
  type_line cs "/script exec Irssi::command(\"automatio search $2\")" 5
  pane cs
  tmux kill-session -t cs
  cat -v "$work/$1.log"
  expect "$work/$1.log" "term_charset $1"
  if grep -qaiE "error in script|undefined value" "$work/$1.log"; then echo "SCRIPT ERROR with $1"; fail=1; fi
}
charset_case ISO-8859-2 '\xae\xf0\xb9\xe8 \xfc'
expect "$work/ISO-8859-2.log" "$(printf 'Found 100%% of \xae\xf0\xb9\xe8 \xfc')"
charset_case ISO-IR-101 'cats'
expect "$work/ISO-IR-101.log" "Found 100% of cats"

# A Perl where Encode finds no encoding at all: forced by replacing find_encoding.
echo "== irssi without any encoding"
tmux new-session -d -s ne -x 200 -y 50 "irssi --home=$work/ir-ne"
sleep 4
type_line ne "/script exec require Encode; no warnings; *Encode::find_encoding = sub { return undef };" 2
type_line ne "/script load $work/automatio.pl"
type_line ne "/automatio search cats" 3
type_line ne "/echo irssi-still-here" 1
pane ne > "$work/noencoding.txt"
tmux kill-session -t ne
cat "$work/noencoding.txt"
expect "$work/noencoding.txt" "automatio: not loaded."
expect "$work/noencoding.txt" "Unknown command: automatio"
expect "$work/noencoding.txt" "irssi-still-here"
exit $fail
