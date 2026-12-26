#!/bin/bash
# In the system, new: installs the packages beside this, as a user would, and
# tries each program of theirs that has a window: it starts, shows a window
# and quits when asked to, twice, as the second time it reads what it kept.
# Then the tests given beside them, of what an app does.
set -u
cd /tmp
fail() { echo "FAILED: $*"; exit 1; }

# air/OS starts in 1970 here, when no certificate is valid.
date -u -s "@$(cat /given/now)" > /dev/null
SECONDS=0

wait_for() { # <seconds> <command>...
	local until=$((SECONDS + $1))
	shift
	until "$@"; do
		[ $SECONDS -lt $until ] || return 1
		sleep 1
	done
}

# What hey is answered, in 5 seconds: Flit has windows, beside the one it shows,
# that answer nothing, and hey would wait for them for good.
ask() { # <argument of hey>...
	local hey tick
	hey "$@" > answer 2>&1 &
	hey=$!
	for tick in $(seq 50); do
		kill -0 $hey 2> /dev/null || { wait $hey; cat answer; return; }
		sleep 0.1
	done
	{ kill -9 $hey; wait $hey; } 2> /dev/null
	return 1
}

desktop() { ask Deskbar get Window 0 | grep -q result; }
wait_for 300 desktop || fail "no desktop"
echo "the desktop is there after $SECONDS s"

# The system changes packages of its own as it first starts, and refuses
# others meanwhile.
change() {
	local try
	for try in $(seq 30); do
		pkgman "$@" > pkgman.log 2>&1 && return
		grep -q 'already in progress' pkgman.log || break
		sleep 5
	done
	cat pkgman.log
	return 1
}
change add-repo "$(cat /given/store)" || fail "the store was not added"
change install -y /given/*.hpkg || fail "not installed"
echo "installed"

programs() { # those with a window: of apps/, and a native game's of Games'
	local package path
	for package in /given/*.hpkg; do
		package list -p "$package"
	done | grep -E '^(apps/([^/]+/)?|data/Games/games/[^/]+/)[^/]+$' | while IFS= read -r path; do
		path=/boot/system/$path
		[ -f "$path" ] && [ -x "$path" ] && [ ! -L "$path" ] || continue
		catattr -d BEOS:APP_SIG "$path" > /dev/null 2>&1 && echo "$path"
	done
}

# Its first window that shows, and has a size.
window() { # <process>, as others of an app's may have its signature
	local i frame
	for i in $(seq 0 7); do
		frame=$(ask "$1" get Frame of Window $i) || continue
		frame=$(sed -n 's/.*BRect(\(.*\)).*/\1/p' <<< "$frame")
		[ -n "$frame" ] || return 1  # there are no more
		ask "$1" get Hidden of Window $i | grep -q FALSE || continue
		awk -F', ' '{ exit !($3 - $1 > 20 && $4 - $2 > 20) }' <<< "$frame" || continue
		echo "$frame"
		return
	done
	return 1
}

try() { # <program>
	local pid frame code until
	"$1" > program.log 2>&1 &
	pid=$!
	until=$((SECONDS + 120))
	until frame=$(window $pid); do
		if ! kill -0 $pid 2> /dev/null; then
			wait $pid; echo "it stopped, with $?:"; cat program.log; return 1
		fi
		if [ $SECONDS -ge $until ]; then echo "no window:"; cat program.log; return 1; fi
		sleep 1
	done
	echo "window $(tr -d ' ' <<< "${1##*/}") $frame"
	# For vm/run.sh to take its picture, once it is drawn.
	sleep 5
	kill -0 $pid 2> /dev/null || { echo "it stopped by itself:"; cat program.log; return 1; }
	ask $pid quit > /dev/null
	gone() { ! kill -0 $pid 2> /dev/null; }
	wait_for 60 gone || { echo "it did not quit:"; cat program.log; return 1; }
	wait $pid
	code=$?
	[ $code = 0 ] || { echo "it quit with $code:"; cat program.log; return 1; }
}

programs > programs
[ -s programs ] || echo "no program with a window"
failed=0
while IFS= read -r program <&3; do
	echo "$program"
	try "$program" && try "$program" && continue
	echo "FAILED: $program"
	failed=1
	kill -9 $! 2> /dev/null  # if it still runs
done 3< programs
for given in /given/*.test; do
	[ -f "$given" ] || continue
	test=$(basename "$given" .test)
	echo "the test of $test"
	"$given" --color never --verbose 2>&1 | tee test.log
	# By its own word too: bash runs a file cut short or empty as a script, and
	# is content.
	[ "${PIPESTATUS[0]}" = 0 ] && grep -q '^Test Successful' test.log && continue
	echo "FAILED: the test of $test"
	failed=1
done
[ $failed = 0 ] || exit 1
echo "all is well"
