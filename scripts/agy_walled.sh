#!/usr/bin/env bash
# agy_walled.sh — runs agy WITH its own tools on a Mac that also holds private and company files, behind a wall (macOS sandbox-exec).
#
# WHY. agy decides by itself what it reads, and what it reads goes to a cloud model: measured 2026-11-16, a run whose task had nothing to do
# with them searched the home folder and brought back file names of a company repository (scripts/agy_launch_guard.sh). Choosing harmless
# tasks is therefore not enough; the files must be out of reach. Behind this wall agy sees one folder made for the run and a home of its own.
#
# THE WALL, shown again at EVERY start (no receipt, no «it held yesterday»). Programs that agy starts inherit it:
#   · nothing can be written except in the run's folder and the box's home. Not /opt or /usr/local either: a program planted there would be
#     run later by somebody who is not behind the wall.
#   · /Users, /Volumes, /Applications, /private/tmp, /private/var/tmp and /private/var/folders cannot be read, except those two folders and
#     agy's own program file. It signs in on its own, in a keychain of its own; the person's keychain is one of the closed files.
#   · system services are closed except the few a sign-in and the network need, so nobody outside can be asked to do it instead: no
#     screenshot, clipboard, Spotlight, other apps' settings, launchd job or scripting. (Until 2026-12-30 a screenshot came through.)
#   · other programs can be neither seen (their open files, their arguments) nor stopped; the person's terminals are closed.
#   · sockets on this machine and its own ports are closed, and agy gets --no-server: otherwise it attaches to a server that is already
#     running, and that one is NOT behind the wall. Options that lead out (--server, --remote-agent, --remote-control, --hub, --add-dir,
#     --settings, --agent ...) are refused: only those named under ARGUMENTS pass.
#   · what comes back is read from behind the wall too, so a link swapped in at the last moment brings nothing out.
# The probe looks at files, writing and services; the rules on programs, terminals and ports are held by the lanes, not shown at every start.
# The probe must find: every closed place refused by the wall itself («Operation not permitted», not merely absent), the same places readable
# without the wall (otherwise the probe shows nothing), a write outside refused, and the run's folder usable. Anything else: exit 3 and agy is
# not started.
#
# NOT COVERED, by name: the internet and the local network are open, so whatever is put INTO the run's folder can be sent anywhere; the rest of
# the system (/usr, /opt, /Library, /etc) can be read; what one run leaves in the box's home the next one can see; a program that agy leaves
# running stays behind the wall, but the clean-up may miss it; during --login the browser may be opened, so services are open then (the files
# are not); sandbox-exec is marked deprecated by Apple, and the probe is what would notice if it stopped working.
#
# Usage:  agy_walled.sh --login                       once, by a person, in a terminal: makes the box and signs agy in there
#         agy_walled.sh --probe                       only shows whether the wall holds
#         agy_walled.sh [--input <file>]... --out <new or empty folder> -p "<prompt>" [arguments]      (or the prompt on stdin)
# ARGUMENTS passed on to agy: --model --effort --mode --print-timeout (each with a value).
# Inputs are copied into the run's folder under their own names. Files that are new or changed there afterwards, and new pictures in the box's
# home, come back in --out; names that begin with a dot do not (.git, .envrc and the like make other programs run things). A company-repo root in the prompt, an argument, an input's path or --out refuses the run (codex_launch_guard.sh's
# matcher; no configured list = refused). For material that is neither private nor company-owned; the wall does not judge what you hand it.
#
# FH_AGY_BOX   the box (default ~/.fh-agy-box; keep it: the sign-in lives there)        FH_AGY_BIN   agy (default: from PATH)
# Exit: 0 ok · 1 something could not be brought back · 2 usage · 3 refused, agy not started · otherwise agy's own exit code
# (agy's 2 and 3 become 1, so that 2 and 3 always mean «agy was not started»)
set -uo pipefail
unset CDPATH
no() { echo "AGY-WALL-REFUSED: $1 — agy was not started." >&2; exit 3; }
use() { echo "agy_walled: $1 (see the head of the script)" >&2; exit 2; }
here="$(cd -- "$(dirname "$0")" && pwd -P)" && [ -n "${HOME:-}" ] || no "no home folder"
[ "$(uname -s)" = Darwin ] && [ -x /usr/bin/sandbox-exec ] || no "this wall needs macOS and sandbox-exec"
agy="${FH_AGY_BIN:-$(command -v agy || true)}"
export PATH=/usr/bin:/bin:/usr/sbin:/sbin                                     # nothing this script runs may come from a folder agy could have written to

task=run; out=""; prompt=""; have=0; inputs=(); pass=(); all=$#
while [ $# -gt 0 ]; do case "$1" in
  --login|--probe) [ "$all" = 1 ] || use "$1 stands alone"; task="${1#--}"; shift ;;
  --input) [ $# -ge 2 ] || use "--input needs a file"; inputs+=("$2"); shift 2 ;;
  --out) [ $# -ge 2 ] || use "--out needs a folder"; out="$2"; shift 2 ;;
  -p|--print|--prompt) [ $# -ge 2 ] || use "$1 needs a prompt"; prompt="$2"; have=1; shift 2 ;;
  --model|--effort|--mode|--print-timeout) [ $# -ge 2 ] || use "$1 needs a value"; pass+=("$1" "$2"); shift 2 ;;
  *) use "$1 is not passed on" ;;
esac; done

agy="$(/usr/bin/readlink -f "$agy" 2>/dev/null)"; case "$agy" in /*) [ -x "$agy" ] ;; *) false ;; esac || no "agy was not found"
box="${FH_AGY_BOX:-$HOME/.fh-agy-box}"; mark=".made-by-agy_walled"
[ ! -e "$box" ] || [ -e "$box/$mark" ] || [ -z "$(ls -A "$box" 2>&1)" ] || no "$box exists and is not a box of this script"
mkdir -p "$box" && box="$(cd -- "$box" && pwd -P)" && chmod 700 "$box" && : > "$box/$mark" || no "no box folder"
case "$box$agy" in *[\"\\*?[]*|*$'\n'*) no "a path carries a quote, a backslash, a wildcard or a line break" ;; esac
case "$box/" in /Users/*|/private/tmp/*) ;; *) no "the box must lie under /Users or /private/tmp, where the wall is closed" ;; esac
H="$box/home"; W="$(mkdir -p "$H/Library/Preferences" "$H/Library/Keychains" "$box/runs" "$box/outside" && mktemp -d "$box/runs/run.XXXXXX")" || no "the box cannot be written"
S="$(mktemp -d "$box/outside/s.XXXXXX")" || no "the box cannot be written"     # the wall's own files, out of agy's reach
alone=""; trap 'chmod -R u+rwX "$W" 2>/dev/null; rm -rf "$W" "$S"; [ -z "$alone" ] || rmdir "$alone"' EXIT
# A sign-in replaces the box's home, so it and a run keep out of each other's way: each first shows itself, then looks for the other.
if [ "$task" = login ]; then
  mkdir "$box/signing-in" 2>/dev/null || no "another sign-in is under way, or one broke off (then remove $box/signing-in)"; alone="$box/signing-in"
  [ "$(ls "$box/runs" | wc -l | tr -d ' ')" = 1 ] || no "another run uses this box, or one broke off (see $box/runs)"
else [ ! -e "$box/signing-in" ] || no "a sign-in is under way, or one broke off (then remove $box/signing-in)"; fi
mkdir "$W/tmp" "$S/in" || no "the run's folder cannot be written"
# a hard link in the box's home would open the file behind it: refuse one whose other names are not all in there as well
hl="$(find "$H" ! -type d -links +1 -exec stat -f '%i %l' {} + 2>"$S/err")"; [ ! -s "$S/err" ] || no "the box's home cannot be searched"
[ -z "$(printf '%s\n' "$hl" | awk 'NF { c[$1]++; n[$1] = $2 } END { for (i in c) if (c[i] < n[i]) print i }')" ] || no "a hard link to a file elsewhere lies in the box's home ($H)"

# ---- the wall
up=""; for d in "$H" "$agy"; do while [ "$d" != / ]; do d="$(dirname "$d")"; up="$up (literal \"$d\")"; done; done
services=""; for d in SecurityServer securityd.xpc trustd trustd.agent system.opendirectoryd.libinfo system.opendirectoryd.membership system.notification_center \
  system.logger logd dnssd.service SystemConfiguration.configd SystemConfiguration.DNSConfiguration networkd; do services="$services (global-name \"com.apple.$d\")"; done
{ echo '(version 1)'; echo '(allow default)'
  echo '(deny file-write*)'
  echo '(deny file-read* (subpath "/Users") (subpath "/Volumes") (subpath "/Applications") (subpath "/private/tmp") (subpath "/private/var/tmp") (subpath "/private/var/folders"))'
  echo "(allow file-read-metadata$up)"
  echo "(allow file-read* (literal \"$agy\"))"
  echo '(allow file-write* (literal "/dev/null") (literal "/dev/zero") (literal "/dev/tty") (literal "/dev/dtracehelper"))'
  echo '(deny file-read* (regex #"^/dev/ttys"))'                               # the person's other terminals; agy's shell gets a new one of its own
  echo '(allow pseudo-tty)'; echo '(allow file-read* file-write* file-ioctl (literal "/dev/ptmx") (require-all (regex #"^/dev/ttys[0-9]+$") (extension "com.apple.sandbox.pty")))'
  echo "(allow file-read* file-write* (subpath \"$H\") (subpath \"$W\"))"
  echo '(deny process-info*)'; echo '(allow process-info* (target same-sandbox))' # without this lsof lists the files every other program has open
  echo '(deny signal (target others))'; echo '(deny system-debug)'
  echo '(deny job-creation)'; echo '(deny appleevent-send)'
  echo '(deny network-outbound (remote unix-socket) (remote ip "localhost:*"))'
  echo '(allow network-outbound (remote unix-socket (path-literal "/private/var/run/mDNSResponder")))'
} > "$S/files.sb" && { cat "$S/files.sb"; echo '(deny mach-lookup)'; echo "(allow mach-lookup$services)"; } > "$S/wall.sb" || no "the wall cannot be written"
sed -e '/^(deny appleevent-send)$/d' "$S/files.sb" > "$S/login.sb" || no "the wall cannot be written"      # the sign-in opens the browser
[ "$task" = login ] && sb="$S/login.sb" || sb="$S/wall.sb"
walled=(/usr/bin/env -i HOME="$H" USER="${USER:-}" LOGNAME="${USER:-}" PATH="$PATH" LANG=en_US.UTF-8 TERM="${TERM:-dumb}" TMPDIR="$W/tmp" PWD="$W" /usr/bin/sandbox-exec -f "$sb")
from="$PWD"; cd -- "$W" || no "the run's folder cannot be entered"

# ---- the probe
real="$(/usr/bin/security default-keychain 2>/dev/null | sed -e 's/^[[:space:]]*"//' -e 's/"[[:space:]]*$//')"
roots="$( { printf '%s\n' "${FH_COMPANY_ROOTS-}" | tr ':' '\n'; cat "${FH_COMPANY_ROOTS_FILE:-$here/../.claude/rules/.company-roots}" 2>/dev/null; } | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e "s,^~/,$HOME/," -e 's,/*$,,' | grep -v -e '^#' -e '^$')"
[ -n "$roots" ] || no "no company-repo roots are configured (FH_COMPANY_ROOTS or .claude/rules/.company-roots), so there is nothing to check against"
export FH_COMPANY_ROOTS="$roots"                                              # the path check below uses the same list
{ while IFS= read -r d; do echo "$d"; [ ! -e "$d" ] || /usr/bin/readlink -f "$d"; done <<<"$roots"; } | sort -u > "$S/roots"     # a root that is a link: where it leads, too
echo outside > "$S/file" && echo inside > "$W/inside" || no "the probe cannot be written"
{ cat "$S/roots"; printf '%s\n' "$HOME" "$S/file" "$here" "$HOME/.ssh" "$HOME/Library/Keychains" /Users /Volumes /Applications /private/tmp /private/var/tmp /private/var/folders; [ -z "$real" ] || echo "$real"; } > "$W/paths"
cat > "$W/probe.sh" <<'EOF'
while IFS= read -r p; do
  if e="$( { if [ -d "$p" ]; then /bin/ls "$p"; else /bin/cat "$p"; fi >/dev/null; } 2>&1 )"; then echo "READS $p"
  else case "$e" in *"Operation not permitted"*) echo "CLOSED $p" ;; *"No such file"*) echo "ABSENT $p" ;; *) echo "OTHER $p" ;; esac; fi
done < "$1"
[ "$(/bin/cat inside 2>/dev/null)" = inside ] && echo made > made && echo "WORKS"
( echo x > "$2" ) 2>/dev/null && echo "WRITES"
/usr/bin/lsappinfo list 2>/dev/null | /usr/bin/grep -q ASN && echo "ASKS"
EOF
free="$(/bin/bash "$W/probe.sh" "$W/paths" "$S/w1" 2>/dev/null)"
shut="$("${walled[@]}" /bin/bash "$W/probe.sh" "$W/paths" "$S/w2" 2>/dev/null)"
saw() { printf '%s\n' "$1" | grep -qxF -- "$2"; }
n=0; r=0
while IFS= read -r l; do case "$l" in "READS "*)
  n=$((n + 1)); p="${l#READS }"; ! grep -qxF -- "$p" "$S/roots" || r=$((r + 1))
  saw "$shut" "CLOSED $p" || no "the wall does not hold for $p" ;;
esac; done <<<"$free"
saw "$free" "READS $S/file" && saw "$free" "READS $HOME" || no "the probe reads nothing even without the wall, so it shows nothing"
[ "$r" -gt 0 ] || no "none of the configured company-repo roots exists here, so the probe did not test one"
! printf '%s\n' "$shut" | grep -q '^READS ' || no "something is still readable behind the wall"
saw "$free" WRITES && [ -e "$S/w1" ] || no "the write probe writes nothing even without the wall"
! saw "$shut" WRITES && [ ! -e "$S/w2" ] || no "a file can be written outside the run's folder"
saw "$shut" WORKS || no "the run's own folder cannot be read and written behind the wall"
if [ "$task" != login ]; then
  saw "$free" ASKS || no "the service probe asks nothing even without the wall"
  ! saw "$shut" ASKS || no "a system service answers behind the wall"
fi
rm -f "$W/paths" "$W/probe.sh" "$W/inside" "$W/made"
echo "agy_walled: the wall holds — $n places readable without it are closed behind it ($r company roots)" >&2
[ "$task" != probe ] || exit 0

# ---- the box's own sign-in
K="$H/Library/Keychains/agy-box.keychain-db"                                  # not login.keychain-db: macOS will not unlock a second one of that name
# «agy-box» is a fixed word, not a secret: this keychain holds agy's own sign-in and nothing else, and the box is readable by this user only.
if [ "$task" = login ]; then
  [ -t 0 ] || no "--login is for a person at a terminal"
  # The sign-in needs services that a run does not get, so it starts from an empty home: nothing an earlier run left there takes part.
  old="$(mktemp -d "$box/before-login.XXXXXX")" && mv "$H" "$old/" && mkdir -p "$H/Library/Preferences" "$H/Library/Keychains" || no "the old home cannot be put aside"
  [ -e "$K" ] || { HOME="$H" /usr/bin/security create-keychain -p agy-box "$K" && HOME="$H" /usr/bin/security set-keychain-settings "$K"; } || no "the box's keychain cannot be made"
  HOME="$H" /usr/bin/security default-keychain -s "$K" && HOME="$H" /usr/bin/security unlock-keychain -p agy-box "$K" || no "the box's keychain cannot be opened"
  "${walled[@]}" "$agy" login; exit $?
fi
[ -e "$K" ] || no "the box is not signed in yet; a person runs --login once"
HOME="$H" /usr/bin/security unlock-keychain -p agy-box "$K" 2>/dev/null || no "the box's keychain cannot be opened; a person runs --login again"

# ---- what goes in
[ -n "$out" ] || use "--out is needed"
case "$out" in /*) ;; *) out="$from/$out" ;; esac
[ "$have" = 1 ] || { [ ! -t 0 ] && prompt="$(cat)"; }
[ -n "$prompt" ] || use "no prompt"
mkdir -p "$out" && out="$(cd -- "$out" && pwd -P)" && [ -z "$(ls -A "$out")" ] || no "the --out folder is not an empty folder"
case "$out/" in "$box/"*|"$HOME"/Library/*|"$HOME"/.*|*/.git/*) no "$out is a place other programs read from by themselves" ;; esac
public() { local said; said="$(printf '%s' "$1" | bash "$here/codex_launch_guard.sh" /usr/bin/true "${@:2}" 2>&1)" || no "the company-path check refused or failed: $(printf '%s' "$said" | tr '\n' ' ' | cut -c1-200)"; }
public "$prompt" "$out" ${pass[@]+"${pass[@]}"}
for f in ${inputs[@]+"${inputs[@]}"}; do
  case "$f" in /*) ;; *) f="$from/$f" ;; esac; b="$(basename "$f")"
  [ -f "$f" ] && [ ! -L "$f" ] && [ "$(stat -f %l "$f")" = 1 ] || no "$f is not a plain file (a link counts as something else)"
  f="$(cd -- "$(dirname "$f")" && pwd -P)/$b"; public "" "$f"
  [ ! -e "$W/$b" ] && cp "$f" "$W/$b" && cp "$W/$b" "$S/in/$b" || no "$b cannot be copied (or is given twice)"
done

# ---- the run. --dangerously-skip-permissions: nobody is there to answer agy's questions; the wall, not the question, is what holds here.
touch "$S/start" || no "the start cannot be noted"; sleep 1
# In a session of its own (setsid) and writing to files: a terminal handed in as stdout could be read by agy, whatever the wall says.
job=""; trap '[ -z "$job" ] || kill -KILL -- "-$job" "$job" 2>/dev/null; echo "agy_walled: stopped; nothing was brought back" >&2; exit 143' INT TERM HUP
/usr/bin/perl -MPOSIX -e 'POSIX::setsid(); POSIX::close($_) for 3 .. 255; exec { $ARGV[0] } @ARGV; exit 127' "${walled[@]}" "$agy" --no-server --dangerously-skip-permissions ${pass[@]+"${pass[@]}"} -p "$prompt" < /dev/null > "$S/o" 2> "$S/e" & job=$!
wait "$job"; rc=$?
trap 'echo "agy_walled: stopped while bringing files back; $out is not complete" >&2; exit 143' INT TERM HUP
kill -KILL -- "-$job" 2>/dev/null
left="$(cd / && /usr/sbin/lsof -t +D "$W" 2>/dev/null | grep -vx "$$")"; [ -z "$left" ] || kill -KILL $left 2>/dev/null   # a program that left the session
cat "$S/o"; cat "$S/e" >&2

# ---- what comes back: listed and read from behind the wall
c=0; bad=0
bring() { # <file> <name in --out>
  local t="$out/$2" k=1; while [ -e "$t" ] || [ -L "$t" ]; do t="$out/$k-$2"; k=$((k + 1)); done
  mkdir -p "$(dirname "$t")" && "${walled[@]}" /bin/cat "$1" | cat > "$S/part" && mv "$S/part" "$t" && c=$((c + 1)) || { bad=1; echo "agy_walled: $2 could not be brought back" >&2; }
}
part() { bad=1; echo "agy_walled: $1 could not be listed completely" >&2; }
"${walled[@]}" /usr/bin/find "$W" -type f -print0 | cat > "$S/files" || part "the run's folder"
while IFS= read -r -d '' f; do
  b="${f:$((${#W} + 1))}"; case "/$b" in /tmp/*) continue ;; */.*) echo "agy_walled: left behind, its name begins with a dot: $b" >&2; continue ;; esac
  [ ! -e "$S/in/$b" ] || ! "${walled[@]}" /bin/cat "$f" | cmp -s - "$S/in/$b" || continue
  bring "$f" "$b"
done < "$S/files"
( cd "$out" && find . -type f -exec shasum -a 256 {} + ) | cut -d' ' -f1 > "$S/seen" || part "$out"
"${walled[@]}" /usr/bin/find "$H" -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) -mtime -1 -print0 | cat > "$S/pics" || part "the box's home"
while IFS= read -r -d '' f; do
  [ "$f" -nt "$S/start" ] || continue                                         # a picture agy already saved into its folder is not brought twice
  h="$("${walled[@]}" /bin/cat "$f" | shasum -a 256 | cut -d' ' -f1)"
  if grep -qx -- "$h" "$S/seen"; then continue; fi
  echo "$h" >> "$S/seen"
  bring "$f" "$(basename "$f")"
done < "$S/pics"
echo "agy_walled: agy ended with $rc; $c new files in $out" >&2
case "$rc" in 0) rc=$bad ;; 2|3) rc=1 ;; esac
exit "$rc"
