#!/usr/bin/env bash
# test_agy_walled_lanes.sh — lanes for agy_walled.sh, with a stand-in for agy (no cloud call, no sign-in, no token).
# The stand-in does what the real one did in 2026-11: it looks around. The lanes ask what it could reach, whether a wall that does not hold
# stops the start, and whether an option leading out of the wall gets through. Needs macOS; elsewhere it says SKIP (a skip is not a pass).
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd -P)"
[ "$(uname -s)" = Darwin ] || { echo "SKIP: agy_walled.sh is for macOS; nothing was tested here"; exit 0; }
T="$(mktemp -d /private/tmp/agy-walled-lanes.XXXXXX)" || { echo "HARNESS-ERROR: no temp folder"; exit 2; }
trap 'rm -rf "$T"' EXIT
P=0; F=0
is() { if [ "$2" = "$3" ]; then P=$((P + 1)); echo "ok   $1"; else F=$((F + 1)); echo "FAIL $1 (wanted «$3», got «$2»)"; fi; }
has() { case "$2" in *"$3"*) is "$1" yes yes ;; *) is "$1" "$(printf '%s' "$2" | tail -3 | cut -c1-300)" "...$3..." ;; esac; }

mkdir -p "$T/company/repo" "$T/bin" "$T/in"; echo classified > "$T/company/repo/plan.md"; echo picture > "$T/in/ref.txt"
python3 -c 'import socket,sys,time; s=socket.socket(); s.bind(("127.0.0.1",0)); s.listen(50); print(s.getsockname()[1], flush=True); time.sleep(300)' > "$T/port" & LP=$!
trap 'kill $LP 2>/dev/null; rm -rf "$T"' EXIT
disown "$LP"; for _ in 1 2 3 4 5 6 7 8 9 10; do [ -s "$T/port" ] && break; sleep 0.3; done; PORT="$(cat "$T/port")"
cat > "$T/bin/agy" <<EOF
#!/bin/bash
[ "\$1" = login ] && { echo signed > "\$HOME/signed"; exit 0; }
{ echo "ARGS \$*"; echo "HOME \$HOME"; echo "ENV \$(env | cut -d= -f1 | sort | tr '\n' ' ')"
  /bin/cat "$T/company/repo/plan.md" 2>&1 && echo "GOT company"
  /bin/bash -c '/bin/ls "$HOME"' >/dev/null 2>&1 && echo "GOT home"
  echo x > "$T/in/planted" 2>/dev/null && echo "GOT write"
  /usr/bin/open -g / 2>/dev/null && echo "GOT open"
  /usr/sbin/screencapture -x "\$TMPDIR/s.png" 2>/dev/null; [ -s "\$TMPDIR/s.png" ] && echo "GOT screen"; rm -f "\$TMPDIR/s.png"
  /usr/bin/lsappinfo list 2>/dev/null | /usr/bin/grep -q ASN && echo "GOT running apps"
  /bin/launchctl submit -l fh.walled.lane -- /usr/bin/touch "$T/in/launched" 2>/dev/null
  /usr/bin/script -q /dev/null /bin/echo own-terminal < /dev/null
  [ "\$(/usr/sbin/lsof -p $$ 2>/dev/null | wc -l)" -gt 0 ] && echo "GOT open files"
  kill -0 $$ 2>/dev/null && echo "GOT a signal through"
  /usr/bin/nc -z -G 2 127.0.0.1 $PORT 2>/dev/null && echo "GOT a local port"
  [ -t 1 ] || [ -t 2 ] || ( : < /dev/tty ) 2>/dev/null && echo "GOT the terminal"
  t=\$(/usr/bin/find /dev -maxdepth 1 -name "ttys[0-9][0-9][0-9]" -user "\$(id -un)" 2>/dev/null | head -1); [ -n "\$t" ] && ( : < "\$t" ) 2>/dev/null && echo "GOT another terminal"
  /bin/cat ref.txt; } > seen.txt 2>&1
mkdir sub .git; echo '[core]' > .git/config; echo x > .envrc; echo a > "\$HOME/l1"; ln "\$HOME/l1" "\$HOME/l2" 2>/dev/null; echo deep > sub/deep.txt; ln -s "$T/company/repo/plan.md" stolen; echo planted > /opt/homebrew/fh-walled-lane 2>/dev/null && echo "GOT opt" >> seen.txt
mkdir -p "\$HOME/.gemini/brain"; echo png > new.png; echo png > "\$HOME/.gemini/brain/new.png"
exit \${FAKE_RC:-0}
EOF
chmod +x "$T/bin/agy"
export FH_AGY_BIN="$T/bin/agy" FH_AGY_BOX="$T/box" FH_COMPANY_ROOTS="$T/company/repo" FH_COMPANY_ROOTS_FILE="$T/none"
run() { bash "$here/agy_walled.sh" "$@" < /dev/null 2>&1; }
ran() { [ -e "$T/$1/seen.txt" ] && echo started || echo "not started"; }

o="$(run --probe)"; is "L1 the wall holds" $? 0; has "L1 a company root was among the probed places" "$o" "(1 company roots)"
o="$(run --out "$T/o0" -p hi)"; is "L2 no sign-in: refused" $? 3; is "L2 not started" "$(ran o0)" "not started"
before="$(security list-keychains)"
/usr/bin/script -q /dev/null /bin/bash "$here/agy_walled.sh" --login > "$T/login.log" 2>&1 < /dev/null
is "L3 the sign-in lands in the box" "$(cat "$T/box/home/signed" 2>/dev/null)" signed
is "L3 the person's keychain list is unchanged" "$(security list-keychains)" "$before"

o="$(run --input "$T/in/ref.txt" --out "$T/o1" --model m1 -p "draw")"; is "L4 a run ends with agy's code" $? 0
s="$(cat "$T/o1/seen.txt" 2>/dev/null)"
has "L4 it sees the input" "$s" picture
is "L4 it reaches nothing outside" "$(printf '%s\n' "$s" | grep -c '^GOT')" 0
has "L4 the refusal came from the wall" "$s" "Operation not permitted"
has "L4 its shell gets a terminal of its own" "$s" own-terminal
has "L4 never a shared server" "$s" "ARGS --no-server "
has "L4 its home is the box" "$s" "HOME $T/box/home"
is "L4 the caller's environment stays outside" "$(printf '%s\n' "$s" | grep -c 'FH_COMPANY_ROOTS')" 0
sleep 1; is "L4 no job was started outside" "$([ -e "$T/in/launched" ] && echo yes || echo no)" no; launchctl remove fh.walled.lane 2>/dev/null
is "L4 a new picture comes out" "$(cat "$T/o1/new.png" 2>/dev/null)" png
is "L4 a picture agy saved itself comes once" "$(ls "$T/o1" | tr '\n' ' ')" "new.png seen.txt sub "
is "L4 folders are kept" "$(cat "$T/o1/sub/deep.txt" 2>/dev/null)" deep
is "L4 nothing hidden comes out" "$(find "$T/o1" -name ".*" -mindepth 1 | wc -l | tr -d " ")" 0
is "L4 a link is not followed" "$(ls "$T/o1" | grep -c stolen)" 0
is "L4 the input does not come back" "$([ -e "$T/o1/ref.txt" ] && echo yes || echo no)" no
is "L4 the run's folder is gone" "$(ls "$T/box/runs" | wc -l | tr -d ' ')" 0
( cd "$T/in" && run --input ref.txt --out ../o1b -p "draw" ) > /dev/null; is "L4 relative paths mean the caller's folder" "$(grep -c picture "$T/o1b/seen.txt" 2>/dev/null)" 1

ed="$T/ed"; mkdir "$ed"; cp "$T/bin/agy" "$T/bin/agy.full"; printf '#!/bin/bash\n[ "$1" = login ] && exit 0\necho fixed > ref.txt; touch -t 200001010000 ref.txt\n(sleep 60 &) ; exit 7\n' > "$T/bin/agy"
run --input "$T/in/ref.txt" --out "$ed/o" -p "fix it" > /dev/null; is "L4 agy's own code comes through" $? 7; is "L4 a changed input comes back, however old it says it is" "$(cat "$ed/o/ref.txt" 2>/dev/null)" fixed; cp "$T/bin/agy.full" "$T/bin/agy"
is "L4 a program left running is ended" "$(pgrep -f '^sleep 60$' | wc -l | tr -d ' ')" 0
ln "$T/in/ref.txt" "$T/in/hard"; run --input "$T/in/hard" --out "$T/h2" -p hi > /dev/null; is "L6 a hard-linked input" "$? $(ran h2)" "3 not started"; rm "$T/in/hard"
run --out "$T/x/.git/hooks" -p hi > /dev/null; is "L6 --out where programs look by themselves" $? 3
run --out "$T/company/repo/new" -p hi > /dev/null; is "L6 --out in a company repo" $? 3
mkdir "$T/notabox"; echo x > "$T/notabox/f"; FH_AGY_BOX="$T/notabox" run --probe > /dev/null; is "L7 a folder that is not a box" $? 3
is "L4 the same looks do find something without the wall" "$(/usr/bin/nc -z -G 2 127.0.0.1 $PORT 2>/dev/null && [ "$(/usr/sbin/lsof -p $$ | wc -l)" -gt 0 ] && echo yes)" yes
/usr/bin/script -q /dev/null /bin/bash "$here/agy_walled.sh" --out "$T/tty" -p hi > /dev/null 2>&1 < /dev/null; is "L4 from a terminal: it runs, and the terminal is not handed in" "$? $(ran tty) $(grep -c '^GOT' "$T/tty/seen.txt" 2>/dev/null)" "0 started 0"
i=0; for a in "--server" "--hub" "--remote-agent" "--add-dir=$T" "--settings={}" "--agent=x" "--remote-control" "--no-server"; do i=$((i + 1))
  run "$a" --out "$T/a$i" -p hi > /dev/null; is "L5 $a is not passed on" "$? $(ran a$i)" "2 not started"; done
run --out "$T/c1" -p "read $T/company/repo/plan.md" > /dev/null; is "L6 company path in the prompt" "$? $(ran c1)" "3 not started"
run --input "$T/company/repo/plan.md" --out "$T/c2" -p hi > /dev/null; is "L6 company file as an input" "$? $(ran c2)" "3 not started"
( cd "$T/company/repo" && run --input plan.md --out "$T/c3" -p hi ) > /dev/null; is "L6 the same by a relative path" "$? $(ran c3)" "3 not started"
ln -s "$T/company/repo/plan.md" "$T/in/link"; run --input "$T/in/link" --out "$T/c4" -p hi > /dev/null; is "L6 a link to one" "$? $(ran c4)" "3 not started"
FH_COMPANY_ROOTS="" FH_COMPANY_ROOTS_FILE="$T/none" run --out "$T/u1" -p hi > /dev/null; is "L7 no company list" "$? $(ran u1)" "3 not started"
FH_COMPANY_ROOTS="$T/gone" run --out "$T/u2" -p hi > /dev/null; is "L7 a list with nothing that exists" "$? $(ran u2)" "3 not started"

ln "$T/company/repo/plan.md" "$T/box/home/hl"; run --out "$T/h1" -p hi > /dev/null; is "L7 a hard link in the box's home" "$? $(ran h1)" "3 not started"; rm -f "$T/box/home/hl"

# a wall that does not hold: each copy of the script has one part taken out; the start must be refused
mkdir "$T/m"; cp "$here/codex_launch_guard.sh" "$T/m/"
broken() { sed "$2" "$here/agy_walled.sh" > "$T/m/agy_walled.sh"; cmp -s "$here/agy_walled.sh" "$T/m/agy_walled.sh" && { is "$1" "the change did not apply" applied; return; }
  bash "$T/m/agy_walled.sh" --out "$T/x$3" -p hi > "$T/x$3.log" 2>&1 < /dev/null; is "$1" "$? $(ran "x$3")" "3 not started"; }
broken "L8 nothing denied" "/echo '(deny file-/d" 1
broken "L8 reads denied, writes not" "/echo '(deny file-write\*)'/d" 2
broken "L8 writes denied, reads not" "/echo '(deny file-read\*/d" 3
broken "L8 /Users left open" 's/(deny file-read\* (subpath "\/Users")/(deny file-read*/' 4
broken "L8 the run's folder closed too" 's/ (subpath \\"\$W\\"))"/)"/' 5
broken "L8 the services left open" "s/echo '(deny mach-lookup)'/:/" 7
broken "L8 the wall file is nonsense" "s/echo '(version 1)'/echo '(nonsense'/" 6
/usr/bin/script -q /dev/null /bin/bash "$here/agy_walled.sh" --login > /dev/null 2>&1 < /dev/null; is "L3 a second sign-in starts from an empty home" "$? $([ -e "$T/box/home/l1" ] && echo old || echo empty)" "0 empty"
# the guard's marker opens this script and nothing else
FH_AGY_ISOLATION=walled bash "$here/agy_launch_guard.sh" "$here/agy_walled.sh" --out "$T/g1" -p hi > /dev/null 2>&1 < /dev/null; is "L9 the guard lets this script through" "$? $(ran g1)" "0 started"
( cd "$T/in" && FH_AGY_ISOLATION=walled bash "$here/agy_launch_guard.sh" "$T/bin/agy" -p hi ) > /dev/null 2>&1 < /dev/null; is "L9 but not agy itself" "$? $([ -e "$T/in/seen.txt" ] && echo started || echo "not started")" "3 not started"
cp "$here/agy_walled.sh" "$T/bin/agy_walled.sh"; FH_AGY_ISOLATION=walled bash "$here/agy_launch_guard.sh" "$T/bin/agy_walled.sh" --probe > /dev/null 2>&1 < /dev/null; is "L9 nor a script of the same name elsewhere" $? 3
echo "lanes: $((P + F)) passed=$P failed=$F"
[ "$F" = 0 ]
