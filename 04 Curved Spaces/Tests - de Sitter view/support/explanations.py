#!/usr/bin/env python3
#	explanations.py
#
#	Added January 2027 (Curved Spaces Deep Tiling, version 6.3.15):  part of test 25
#	(see "Read Me - Tests.txt").
#
#		python3 support/explanations.py <file to write> [folder or file ...]
#
#	finds the hover explanations in the program's source and writes one a line, as
#
#		file:line <tab> text
#
#	for "test-explanations --texts <file>", which reads each as the program's users will:  one or
#	two plain sentences, none too long.  Each side of a "? :" counts as a text of its own, string
#	literals that follow each other are joined, and %@, %g and the like become a short word or number.
#
#	It also fails if the source still gives a control one of macOS's own tips (-setToolTip:),
#	which the program's key couldn't turn off, or an alert a button without an explanation.
#
#	A control that has no text at all can't be seen here.  Test 27 finds those, in the program itself.

import os
import re
import sys

TOKEN = re.compile(r'//[^\n]*|/\*.*?\*/|@?"(?:[^"\\\n]|\\.)*"|\'(?:[^\'\\\n]|\\.)*\'|[A-Za-z_]\w*|\d[\w.]*|\s+|.', re.S)

#	Tables whose rows hold an explanation among other things:  there, each long text is one.
TABLES = {"gVarietySliders", "gSyntheticSliders", "theChoices", "theItems"}
LONG_TEXT = 50

#	Functions that take an explanation, and which of their arguments it is.
TAKE_TEXTS = {"SetOnOffButton": 3, "AddAlertButton": 2, "SetTabExplanations": 1, "AddBarButton": 7, "AddLink": 4, "AddButton": 8, "AddTextBox": 5}

#	The explanations' own rules and choices, which name no control, and test 27.
NOT_TEXTS = {"CurvedSpacesExplanations.c", "CurvedSpacesExplanationsTest.m"}

#	The one place where a control's own tip is cleared, and the alerts of files that
#	don't know the explanations' header (they look for -setExplanation: at run time).
MAY_SET_TOOL_TIP	= {"CurvedSpacesExplained.m"}
MAY_ADD_BUTTONS		= {"CurvedSpacesExplained.m", "CurvedSpacesRenderer.m", "GeometryGamesRenderer.m"}


def unescape(literal):
	text = literal[literal.index('"') + 1:-1]
	simple = {"n": "\n", "t": "\t", "r": "\r", '"': '"', "\\": "\\", "'": "'"}
	return re.sub(r'\\(u[0-9a-fA-F]{4}|U[0-9a-fA-F]{8}|.)',
		lambda m: chr(int(m.group(1)[1:], 16)) if m.group(1)[0] in "uU" and len(m.group(1)) > 1 else simple.get(m.group(1), "\\" + m.group(1)), text)


def tokens_of(source):
	"""The source as (kind, text, line), without spaces and comments;  kind is 'string', 'name', 'edge'
	(a brace at the beginning of a line, which begins or ends a function) or 'other'."""
	result = []
	line = 1
	for match in TOKEN.finditer(source):
		token = match.group(0)
		if token.startswith("//") or token.startswith("/*") or token.isspace():
			pass
		elif token.endswith('"') and len(token) > 1:
			result.append(("string", unescape(token), line))
		elif re.match(r'[A-Za-z_]', token):
			result.append(("name", token, line))
		elif token in "{}" and (match.start() == 0 or source[match.start() - 1] == "\n"):
			result.append(("edge", token, line))
		else:
			result.append(("other", token, line))
		line += token.count("\n")
	return result


OPEN, CLOSE = "([{", ")]}"


def expression(tokens, start, stops, stop_names=()):
	"""The index at which the expression that begins at start ends:  at one of stops, or a name, outside of brackets."""
	depth = 0
	for i in range(start, len(tokens)):
		kind, text, _ = tokens[i]
		if kind in ("other", "edge"):
			if depth == 0 and text in stops:
				return i
			if text in OPEN:
				depth += 1
			elif text in CLOSE:
				depth -= 1
				if depth < 0:
					return i
		elif kind == "name" and depth == 0 and text in stop_names:
			return i
	return len(tokens)


def arguments(tokens, start):
	"""A call's arguments, as pairs of indices;  start is the index after its opening bracket."""
	result = []
	while True:
		end = expression(tokens, start, ",")
		result.append((start, end))
		if end >= len(tokens) or tokens[end][1] != ",":
			return result
		start = end + 1


def plain(text):
	text = re.sub(r'%(?:\d+\$)?[-+ #0]*\d*(?:\.\d+)?(?:hh|h|ll|l|z|q)?[dugfeixXs]', "12", text)
	return text.replace("%@", "Xxxxx").replace("%%", "%")


def texts(tokens, start, end):
	"""The texts that an expression may give:  (line, text), and whether it is a whole one."""
	result = []
	i = start
	while i < end:
		kind, text, line = tokens[i]
		if kind == "name" and text in ("stringWithFormat", "initWithFormat", "stringByAppendingFormat", "stringByAppendingString"):
			#	The format is the text;  what fills it in may be anything.  A text that is added to another is checked with it at run time.
			stop = expression(tokens, i + 2, "]")
			inner = texts(tokens, i + 2, stop)
			if text in ("stringWithFormat", "initWithFormat"):
				format_end = expression(tokens, i + 2, ",]")
				result += texts(tokens, i + 2, format_end)
			else:
				result += [(n, t, False) for n, t, _ in inner]
			i = stop
			continue
		if kind == "string":
			joined = text
			while i + 1 < end and tokens[i + 1][0] == "string":
				i += 1
				joined += tokens[i][1]
			#	a dictionary's key, or a title that is compared
			if not (i + 1 < end and tokens[i + 1][1] == ":" and " " not in joined):
				result.append((line, plain(joined), True))
		i += 1
	return result


def scan(path):
	source = open(path, encoding="utf-8").read()
	tokens = tokens_of(source)
	name = os.path.basename(path)
	found = []
	problems = []
	function = ""	#	the C function or the method that the tokens are in
	depth = 0
	i = 0
	while i < len(tokens):
		kind, text, line = tokens[i]
		following = tokens[i + 1][1] if i + 1 < len(tokens) else ""
		if kind == "edge":	#	(#if and #else may hold half a pair of braces each, but never a function's own)
			depth = (1 if text == "{" else 0)
		if kind == "other" and text in "{}":
			depth += (1 if text == "{" else -1)
		if kind == "name" and depth == 0 and following == "(":
			function = text

		if kind == "name" and text == "setToolTip" and following == ":" and name not in MAY_SET_TOOL_TIP:
			problems.append("%s:%d:  a control gets a tip of macOS's own (-setToolTip:)" % (name, line))
		if kind == "name" and text == "addButtonWithTitle" and name not in MAY_ADD_BUTTONS:
			problems.append("%s:%d:  an alert gets a button without an explanation (use AddAlertButton)" % (name, line))

		spans = []
		if kind == "name" and text in ("setExplanation", "explanation") and following == ":" and tokens[i + 4][1] != "*":
			#	(a method's own parameter has its type, "(NSString *)", there)
			end = expression(tokens, i + 2, "]")
			for j in range(i + 3, end):	#	the message's next part, as in "explanation:... tag:..."
				if (tokens[j][0] == "name" and j + 1 < end and tokens[j + 1][1] == ":" and tokens[j - 1][0] in ("string", "name")
				 or tokens[j][0] == "name" and j + 1 < end and tokens[j + 1][1] == ":" and tokens[j - 1][1] in (")", "]")):
					if expression(tokens, i + 2, "", (tokens[j][1],)) == j:
						end = j
						break
			spans = [(i + 2, end)]
		elif kind == "name" and text == "setValue" and following == ":":
			end = expression(tokens, i + 2, "]", ("forKey",))
			if end + 2 < len(tokens) and tokens[end][1] == "forKey" and tokens[end + 2][1] == "explanation":
				spans = [(i + 2, end)]
		elif kind == "name" and text in TAKE_TEXTS and following == "(" and depth > 0:
			parts = arguments(tokens, i + 2)
			if TAKE_TEXTS[text] < len(parts):
				spans = [parts[TAKE_TEXTS[text]]]
		elif kind == "name" and ("xplanation" in text or text in TABLES) and function != "TestTexts":
			#	theExplanation = ...;  gSomeExplanations[...] = {...};
			j = i + 1
			while j < len(tokens) and tokens[j][1] == "[":
				j = expression(tokens, j + 1, "]") + 1
			if j < len(tokens) and tokens[j][1] == "=" and tokens[j + 1][1] != "=" and tokens[i - 1][1] not in ("(", "&&", "||", "!", "->", "."):
				spans = [(j + 1, expression(tokens, j + 1, ";"))]
		elif kind == "name" and text == "return" and "Explanation" in function and depth > 0:
			spans = [(i + 1, expression(tokens, i + 1, ";"))]
		elif kind == "string" and len(text) >= LONG_TEXT and "Explanation" in function and depth > 0 and tokens[i - 1][0] != "string":
			spans = [(i, expression(tokens, i, ",;)]}"))]	#	such a function's table of texts

		for start, end in spans:
			for n, t, whole in texts(tokens, start, end):
				if not whole or (" " not in t and t[-1:] != "."):	#	a name, not a text
					continue
				if text in TABLES and len(t) < LONG_TEXT:
					continue
				found.append((name, n, t))
		i += 1
	return found, problems


def main():
	if len(sys.argv) < 2:
		sys.exit(__doc__ or "usage:  explanations.py <file to write> [folder or file ...]")
	here = os.path.dirname(os.path.abspath(__file__))
	program = os.path.join(here, "..", "..")
	places = sys.argv[2:] or [
		os.path.join(program, "Source - iOS & macOS", "Classes - macOS"),
		os.path.join(program, "Source - iOS & macOS", "Classes - iOS-macOS"),
		os.path.join(program, "Source - common", "C code"),
		os.path.join(program, "..", "Shared")]
	paths = []
	for place in places:
		if os.path.isdir(place):
			for folder, _, names in sorted(os.walk(place)):
				paths += [os.path.join(folder, n) for n in sorted(names) if n.endswith((".m", ".c"))]
		else:
			paths.append(place)

	found = []
	problems = []
	for path in paths:
		if os.path.basename(path) in NOT_TEXTS:
			continue
		f, p = scan(path)
		found += f
		problems += p

	seen = set()
	with open(sys.argv[1], "w", encoding="utf-8") as out:
		for name, line, text in found:
			if (name, line, text) not in seen:
				seen.add((name, line, text))
				out.write("%s:%d\t%s\n" % (name, line, text.replace("\n", "\\n").replace("\t", "\\t")))
	for problem in problems:
		print("FAILED  " + problem)
	print("%d explanations in the source, %d faults in how they are given" % (len(seen), len(problems)))
	sys.exit(1 if problems else 0)


main()
