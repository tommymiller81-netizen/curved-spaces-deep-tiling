#!/bin/bash
#
#	explanations.sh
#
#	Used by .github/workflows/tests.yml (test 27 in "Read Me - Tests.txt").  Starts the
#	program that the run has built with the argument -ExplanationsTestFolder, which has it
#	test itself (CurvedSpacesExplanationsTest.m) as a user would:  it opens every window,
#	tab, sheet, question and menu, rests the Mac's real pointer on every button, list and
#	box until its explanation shows, clicks every on/off button twice and compares all
#	settings, windows and the view before and after, and makes every choice on the
#	Preferences page.  It looks at every window's layout in each size of the buttons and
#	letters (since version 6.3.18).  It records a movie:  this script presses the Return key
#	for it in the Mac's own save panel, when it finds the file "return.key", and brings the
#	Finder to the front for a while (since version 6.3.18).  It writes notes too, in a
#	folder and with a clipboard of the test's own.  At the end it leaves some work behind:
#	a place in a space, with settings of its own, a saved view, a key, a note, and words in
#	the note window, which is open when the program quits.
#
#	The next launch is made with -ExplanationsTestStage 2, as after an update, by a copy of
#	the program that says it is a later version (since version 6.3.16).  It must find the
#	work and the choices as they were left, and tries the page's Back to the Usual Settings.
#	Then its main window fills the screen, and it asks this script, by the files
#	"finder.front" and "program.front", for the Finder in front and then for itself again
#	(since version 6.3.18).
#
#	With "larger", the script makes one launch in place of these two, on a larger screen
#	(since version 6.3.18).  GitHub's Macs have a small one, and most people a larger one
#	with finer pixels, where the windows show in larger sizes.  A tool of the tests,
#	support/mac/larger-screen.m, makes that screen, which nobody sees, for as long as the
#	launch takes.  The program does there what it does at the first launch.
#
#	With "two-screens" it makes one launch too, with that larger screen beside the Mac's own,
#	whose pixels are coarser (since version 6.3.18).  The program takes every window from the
#	one to the other and back.  Then it opens all of them on the larger one and asks this
#	script, by the file "screen.away", to take that screen away, as if it were unplugged.
#	A second tool of the tests, support/mac/trackpad.m, drags a window with the pointer.
#	Then it's launched once more, with its windows' saved places on a screen that's gone.
#
#	Meanwhile the program's requests of the internet stay in the test, which answers only
#	the question for the latest version.  At each launch the program prints each failed
#	check, then the line
#
#		explanations:  N checks, M failed
#
#	This script prints what the program printed, then the pictures (of its windows with an
#	explanation, of each window in dark and in light, and of the web pages, which this
#	script takes of the screen itself when the program asks for them;  those of the larger
#	screen have names that begin with "large-", and those of two screens with "two-") in
#	base64, between the lines
#
#		PANEL PICTURE <name>.jpg
#		END OF PANEL PICTURE
#
#	as panel-pictures.sh does, so that they can be looked at from the log alone.  It fails
#	unless each launch printed "0 failed".
#
#	The program starts as the Finder starts one, since a program started by its path may
#	not come to the front.  The test needs the usual settings, so the program's preferences
#	are set aside before it and put back after it.  For about twenty-five minutes the test
#	moves the pointer and shows its windows in front of the others:  on a Mac that somebody
#	uses, leave it alone meanwhile.  And there, don't ask for the larger screen or for two,
#	which take the menu bar and every window along to where nobody sees them.
#
#	Usage:
#
#		bash explanations.sh <the built program (.app)> <a new folder> [larger | two-screens]
#
#	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15).

set -u

if [ "$#" -lt 2 ] || [ "$#" -gt 3 ] || { [ "${3:-larger}" != "larger" ] && [ "${3:-}" != "two-screens" ]; }
then
	echo "usage:  bash explanations.sh <program.app> <new folder> [larger | two-screens]"
	exit 2
fi

APP="$1"
FOLDER="$2"
SCREEN=""	#	the process that keeps the larger screen
EXECUTABLE="$APP/Contents/MacOS/CurvedSpaces-DeepTiling"

if [ -e "$FOLDER" ]
then
	echo "explanations:  $FOLDER is there already;  the test needs a new folder"
	exit 2
fi
mkdir -p "$FOLDER" || exit 2
FOLDER="$(cd "$FOLDER" && pwd)"
if [ ! -x "$EXECUTABLE" ]
then
	echo "explanations:  no program at $EXECUTABLE"
	exit 1
fi

#	The program's preferences, set aside for the test
DOMAIN="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
if [ -z "$DOMAIN" ]
then
	echo "explanations:  $APP has no bundle identifier"
	exit 1
fi
defaults export "$DOMAIN" "$FOLDER/preferences-before.plist" || exit 1
put_preferences_back()
{
	defaults delete "$DOMAIN" > /dev/null 2>&1
	defaults import "$DOMAIN" "$FOLDER/preferences-before.plist"
}
trap put_preferences_back EXIT
defaults delete "$DOMAIN" > /dev/null 2>&1

print_pictures()	#	<what their names begin with in the log>
{
	local theCount=0
	local thePicture
	for thePicture in "$FOLDER"/explanation-*.jpg "$FOLDER"/look-*.jpg "$FOLDER"/check-*.jpg	#	(beside them are two that the test itself opens)
	do
		[ -f "$thePicture" ] || continue
		theCount=$((theCount + 1))
		echo "PANEL PICTURE $1$(basename "$thePicture")"
		base64 -b 960 -i "$thePicture"
		echo "END OF PANEL PICTURE"
	done
	echo "explanations:  $theCount pictures written"
}

take_pictures()
{
	#	The pictures of the screen itself, which the program asks for by files "<name>.take" that hold their
	#	places.  Where the Mac doesn't allow this script to take them, the program draws them by its own views.
	local theAsk
	for theAsk in "$FOLDER"/*.take
	do
		[ -s "$theAsk" ] || continue
		screencapture -x -t jpg -R"$(head -n 1 "$theAsk")" "${theAsk%.take}.jpg" \
			|| echo "explanations:  no picture of the screen for $(basename "${theAsk%.take}")"
		rm -f "$theAsk"
	done
}

launch()	#	<its number> <the most seconds that it may take> <the program>
{
	local theOutput="$FOLDER/program-output-$1.txt"
	local theLimit="$2"
	local theApp="$3"
	local theStart="$SECONDS"
	local theSeconds=0
	local theOpener
	local theProgram

	open -W -n --stdout "$theOutput" --stderr "$theOutput" "$theApp" --args \
		-ExplanationsTestFolder "$FOLDER" -ExplanationsTestStage "$1" &
	theOpener=$!
	while kill -0 "$theOpener" 2> /dev/null && [ "$theSeconds" -lt "$theLimit" ]
	do
		take_pictures
		if [ -f "$FOLDER/screen.away" ]	#	(the program has all its pictures of that screen by then)
		then
			rm -f "$FOLDER/screen.away"
			take_screen_away
			echo "explanations:  the larger screen is gone after $theSeconds seconds"
		fi
		if [ -f "$FOLDER/finder.front" ]	#	(another program, and then this one, by opening it once more)
		then
			rm -f "$FOLDER/finder.front"
			osascript -e 'tell application "Finder" to activate'
		fi
		if [ -f "$FOLDER/program.front" ]
		then
			rm -f "$FOLDER/program.front"
			open "$theApp"
		fi
		if [ -f "$FOLDER/return.key" ]	#	(for the Mac's own save panel, which takes no key from the program)
		then
			rm -f "$FOLDER/return.key"
			osascript -e 'tell application "System Events" to key code 36'
		fi
		sleep 0.2
		theSeconds=$((SECONDS - theStart))
	done
	if kill -0 "$theOpener" 2> /dev/null
	then
		#	The program quits by itself once the test is done;  it is stopped if it hasn't within the limit.
		#	(Its command line names the test's own folder, so this finds no other copy of the program.)
		theProgram="$(pgrep -f -- "-ExplanationsTestFolder $FOLDER" | while read -r thePID
			do
				[ "$thePID" != "$theOpener" ] && ps -o comm= -p "$thePID" | grep -q 'CurvedSpaces-DeepTiling$' && echo "$thePID"
			done | head -1)"
		echo "explanations:  launch $1 was still running after $theLimit seconds;  stopped.  Where it was:"
		if [ -n "$theProgram" ]
		then
			sample "$theProgram" 1 -mayDie 2> /dev/null | grep -A 60 'Call graph' | cut -c 1-160
			kill "$theProgram" 2> /dev/null
			sleep 2
			kill -9 "$theProgram" 2> /dev/null
		fi
		kill "$theOpener" 2> /dev/null
	fi
	wait "$theOpener" 2> /dev/null
	echo "explanations:  launch $1 ran for about $theSeconds seconds;  what the program printed:"
	cat "$theOutput"
}

passed()	#	<the number of a launch>
{
	grep -Eq '^explanations:  [0-9]+ checks, 0 failed$' "$FOLDER/program-output-$1.txt"
}

make_larger_screen()	#	[<pictures a second> [<points across of the Mac's own screen> <points down>]]
{
	#	As many points as a 24-inch iMac's screen, with four pixels each.  It becomes the first screen, with the menu bar.
	local TRY
	if ! clang -fobjc-arc -Wall -Wextra -framework Cocoa -o "$FOLDER/larger-screen" "$(dirname "$0")/../mac/larger-screen.m"
	then
		echo "explanations:  FAILED (support/mac/larger-screen.m doesn't build)"
		exit 1
	fi
	"$FOLDER/larger-screen" 2240 1260 3000 "$FOLDER/larger-screen.txt" "$@" &
	SCREEN=$!
	for TRY in $(seq 120)
	do
		[ -s "$FOLDER/larger-screen.txt" ] && break
		kill -0 "$SCREEN" 2> /dev/null || break
		sleep 0.5
	done
	if [ ! -s "$FOLDER/larger-screen.txt" ]
	then
		kill "$SCREEN" 2> /dev/null
		echo "explanations:  FAILED (this Mac has no larger screen to offer)"
		exit 1
	fi
	echo "explanations:  the larger screen has $(cat "$FOLDER/larger-screen.txt")"
}

take_screen_away()
{
	[ -n "$SCREEN" ] || return
	kill "$SCREEN" 2> /dev/null
	wait "$SCREEN" 2> /dev/null
	SCREEN=""
}

make_pictures_smaller()	#	(four pixels to a point make large files)
{
	local thePicture
	for thePicture in "$FOLDER"/explanation-*.jpg "$FOLDER"/look-*.jpg
	do
		[ -f "$thePicture" ] && sips -s format jpeg -s formatOptions 60 "$thePicture" > /dev/null
	done
}

if [ "${3:-}" = "larger" ]
then
	make_larger_screen
	launch 3 2400 "$APP"
	take_screen_away
	make_pictures_smaller
	print_pictures "large-"
	passed 3 && exit 0
elif [ "${3:-}" = "two-screens" ]
then
	#	a MacBook Pro's 120 pictures a second, beside an old display with 60
	make_larger_screen 120 1024 768
	if ! clang -fobjc-arc -framework Cocoa -o "$FOLDER/trackpad" "$(dirname "$0")/../mac/trackpad.m"
	then
		echo "explanations:  FAILED (support/mac/trackpad.m doesn't build)"
		take_screen_away
		exit 1
	fi
	mkdir -p "$FOLDER/fingers"
	"$FOLDER/trackpad" "$FOLDER/fingers" &
	TRACKPAD=$!
	launch 4 1200 "$APP"
	kill "$TRACKPAD" 2> /dev/null
	wait "$TRACKPAD" 2> /dev/null
	take_screen_away
	launch 5 300 "$APP"
	make_pictures_smaller
	print_pictures "two-"
	passed 4 && passed 5 && exit 0
else
	launch 1 1800 "$APP"

	#	The update:  the same program in another place, with a later version in its Info.plist
	NEWER="$FOLDER/a later version/$(basename "$APP")"
	mkdir -p "$FOLDER/a later version"
	if ditto "$APP" "$NEWER" \
	&& plutil -replace CFBundleShortVersionString -string "99.0" "$NEWER/Contents/Info.plist" \
	&& codesign --force --sign - --timestamp=none "$NEWER"
	then
		launch 2 360 "$NEWER"
	else
		echo "explanations:  the copy with a later version couldn't be made" | tee "$FOLDER/program-output-2.txt"
	fi
	rm -rf "$FOLDER/a later version"

	print_pictures ""
	passed 1 && passed 2 && exit 0
fi
echo "explanations:  FAILED (the program didn't print \"0 failed\" at each launch)"
exit 1
