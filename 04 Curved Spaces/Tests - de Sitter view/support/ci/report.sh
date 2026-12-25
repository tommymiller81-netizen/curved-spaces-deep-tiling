#!/bin/bash
#
#	report.sh
#
#	Used by .github/workflows/tests.yml, which has GitHub run the tests at every
#	push (see "Tests on GitHub" in "Read Me - Tests.txt").  It turns what a step
#	printed into one annotation, which GitHub shows on the run's page, and adds
#	the same lines to the run's summary.
#
#	Usage:
#
#		bash report.sh <title> <the step's exit status> <file with what it printed> [<pattern>]
#
#	Status 0 gives a notice with the lines that match <pattern> (an extended
#	regular expression), or with the last 5 lines if there is no pattern.
#	Any other status gives an error with the lines that report a failure and
#	with the last 15 lines.  Lines with "warning:" are counted, and the first
#	of them are shown, in both cases.
#
#	Since version 6.3.11 a notice that would be too long loses lines from its
#	middle rather than its end, so that the step's last lines (its summary)
#	and the warnings still show:  of more than 40 lines that match, or of
#	lines that come to more than 3000 bytes with the warnings, as many of the
#	first as fit and the last 6, with a line that says how many were left out.
#
#	If the environment variable WARN_STATUS holds the step's exit status, the
#	step could not make its check on this computer:  the annotation is then a
#	warning, and this script succeeds.
#
#	Otherwise the script's own exit status is the step's, so a step that ends
#	with this script fails when its command failed.
#
#	Added December 2026 (Curved Spaces Deep Tiling, version 6.2).

set -u

if [ "$#" -lt 3 ]
then
	echo "usage:  bash report.sh <title> <exit status> <output file> [<pattern>]"
	exit 2
fi

TITLE="$1"
STATUS="$2"
OUTPUT="$3"
PATTERN="${4:-}"

MAX_BYTES=3000	#	of the annotation's text;  GitHub cuts long ones short
MAX_LINES=40	#	of the lines that match the pattern
LAST_LINES=6	#	of those, the last ones, which always show (since version 6.3.11)

#	Since version 6.3.11:  the lines on standard input, at most $1 of them in at most $3 bytes:  of more,
#	as many of the first as fit and the last $2, with a line between them that says how many were left out.
KeepEnds()
{
	LC_ALL=C awk -v most="$1" -v last="$2" -v bytes="$3" '
		{ line[NR] = $0;  total += length($0) + 1 }
		END {
			if (NR <= most && total <= bytes) { for (i = 1; i <= NR; i++) print line[i];  exit }
			first = NR - last + 1
			if (first < 1) first = 1
			room = bytes - 80
			for (i = first; i <= NR; i++) room -= length(line[i]) + 1
			n = 0
			for (i = 1; i < first && i < most - last; i++)
			{
				room -= length(line[i]) + 1
				if (room < 0) break
				n = i
			}
			for (i = 1; i <= n; i++) print line[i]
			printf("... %d lines left out here;  the step'"'"'s log has them all\n", first - 1 - n)
			for (i = first; i <= NR; i++) print line[i]
		}'
}

if [ ! -f "$OUTPUT" ]
then
	echo "::error title=$TITLE::The step left no output to report (no file $OUTPUT)."
	[ "$STATUS" = "0" ] && exit 1
	exit "$STATUS"
fi

theWarnings="$(grep -c 'warning:' "$OUTPUT" || true)"
theWarningText=""
if [ "$theWarnings" != "0" ]
then
	theWarningText="$theWarnings line(s) with \"warning:\".  The first of them:
$(grep 'warning:' "$OUTPUT" | head -n 8)"
fi

if [ "$STATUS" = "0" ]
then
	theLevel="notice"
	theHeading="$TITLE:  passed"
	if [ -n "$PATTERN" ]
	then
		#	(the room that the warnings leave;  since version 6.3.11)
		theRoom=$((MAX_BYTES - 1 - $(printf '%s' "$theWarningText" | cut -c 1-240 | wc -c)))
		theText="$(grep -E -- "$PATTERN" "$OUTPUT" | cut -c 1-240 | KeepEnds "$MAX_LINES" "$LAST_LINES" "$theRoom" || true)"
	else
		theText="$(tail -n 5 "$OUTPUT")"
	fi
elif [ -n "${WARN_STATUS:-}" ] && [ "$STATUS" = "$WARN_STATUS" ]
then
	theLevel="warning"
	theHeading="$TITLE:  NOT CHECKED on this computer"
	theText="$(tail -n 5 "$OUTPUT")"
else
	theLevel="error"
	theHeading="$TITLE:  FAILED (exit status $STATUS)"
	theText="$(grep -E -- 'FAIL|\*\*\*|error|differ|did not|DID NOT|No such file|not found' "$OUTPUT" | head -n 25 || true)"
	theText="$theText
...
$(tail -n 15 "$OUTPUT")"
fi

if [ -n "$theWarningText" ]
then
	theText="$theText
$theWarningText"
fi

#	Keep the annotation short, without cutting a character of more than one byte in two.
theText="$(printf '%s' "$theText" | cut -c 1-240 | head -c "$MAX_BYTES" | iconv -c -f UTF-8 -t UTF-8 2>/dev/null || printf '%s' "$theText" | head -c "$MAX_BYTES")"

#	The run's summary, which GitHub shows below the list of jobs.
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]
then
	{
		echo "### $theHeading"
		echo
		echo '```text'
		printf '%s\n' "$theText"
		echo '```'
		echo
	} >> "$GITHUB_STEP_SUMMARY"
fi

#	The annotation.  A workflow command is one line:  %, carriage return and
#	line feed are written %25, %0D and %0A, and in the title also : and , .
escape_text()
{
	local s="$1"
	s="${s//'%'/%25}"
	s="${s//$'\r'/%0D}"
	s="${s//$'\n'/%0A}"
	printf '%s' "$s"
}
escape_title()
{
	local s
	s="$(escape_text "$1")"
	s="${s//:/%3A}"
	s="${s//,/%2C}"
	printf '%s' "$s"
}
echo "::$theLevel title=$(escape_title "$theHeading")::$(escape_text "$theText")"

if [ "$theLevel" = "warning" ]
then
	exit 0
fi
exit "$STATUS"
