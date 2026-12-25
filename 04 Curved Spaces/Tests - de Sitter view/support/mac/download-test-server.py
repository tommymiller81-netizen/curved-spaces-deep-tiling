#!/usr/bin/env python3
#
#	download-test-server.py
#
#	Added December 2026, with the Deep Field Downloads window's sets of fields and its resumed
#	downloads.  See "Tests on GitHub" in "Read Me - Tests.txt".
#
#	A web server on this Mac alone (127.0.0.1), for test 10 (test-deep-field-downloads.m).  It
#	serves one file at /file as NASA's server does, with an ETag, a Last-Modified date and byte
#	ranges (Range, If-Range), so that the program's downloads can be tested without the network.
#	Requests to /control change how it answers the next requests for the file:
#
#		/control?break=N		the next answer ends a second after N bytes of the file, as when the network fails
#		/control?stall=N		the next answer sends N bytes, then nothing for 20 seconds
#		/control?etag=X			the file's ETag becomes "X" (the file itself is the same)
#		/control?ranges=0		ranges are no longer served:  every answer is the whole file (1:  again)
#		/control?rate=N			the answers are sent at about N bytes a second (0:  as fast as it can)
#
#		/control?fail=N		the next answer is the status N (an error), with no file
#
#	Since version 6.3.11 it also stands in for GitHub's list of the program's releases and for a file
#	of a release, which GitHub sends from another address (a redirection), so that a field's sources
#	can be tested (DeepFieldFetch, DeepFieldReleaseFinder):
#
#		/releases?name=F		GitHub's list of releases, as JSON, as /control?releases= sets it:
#									asset	(at first) a draft and three releases, whose newest with a
#											file named F gives /asset as its address
#									none	releases without a file named F
#									error	403, as when GitHub limits the requests
#									badjson	200, but not JSON
#									slow	as asset, after 3 seconds
#		/asset					the release's file, as /control?asset= sets it:
#									ok		(at first) a redirection (302) to /asset-data
#									missing	404
#									wrong	200, the file with one byte changed
#									error	500
#		/asset-data				the file, as /file serves it
#
#	/log answers with a line for each request for the file since the last /log:  its Range and
#	If-Range, and the status of the answer;  for /asset-data with "asset-data " before it, and for
#	/releases and /asset a line "releases <mode>" or "asset <mode> range=<its Range>".
#
#	Usage:	python3 -I download-test-server.py <file>
#	It prints "port <n>" when it is ready, and stops when its standard input is closed.

import email.utils
import http.server
import json
import os
import socket
import sys
import threading
import time
import urllib.parse

CHUNK = 65536

theLock = threading.Lock()
theState = {"break": None, "stall": None, "etag": "v1", "ranges": True, "rate": 0.0, "fail": None,
			"releases": "asset", "asset": "ok"}
theLog = []


class Handler(http.server.BaseHTTPRequestHandler):
	protocol_version = "HTTP/1.1"

	def log_message(self, aFormat, *someArguments):
		pass	#	(quiet:  the test prints what it needs)

	def send_text(self, aText):
		theBody = aText.encode("utf-8")
		self.send_response(200)
		self.send_header("Content-Type", "text/plain; charset=utf-8")
		self.send_header("Content-Length", str(len(theBody)))
		self.send_header("Cache-Control", "no-store")
		self.end_headers()
		self.wfile.write(theBody)

	def do_GET(self):
		theURL = urllib.parse.urlsplit(self.path)
		if theURL.path == "/control":
			with theLock:
				for theKey, theValue in urllib.parse.parse_qsl(theURL.query):
					if theKey in ("break", "stall"):
						theState[theKey] = int(theValue)
					elif theKey == "etag":
						theState["etag"] = theValue
					elif theKey == "ranges":
						theState["ranges"] = (theValue != "0")
					elif theKey == "rate":
						theState["rate"] = float(theValue)
					elif theKey == "fail":
						theState["fail"] = int(theValue)
					elif theKey in ("releases", "asset"):
						theState[theKey] = theValue
			self.send_text("ok\n")
		elif theURL.path == "/log":
			with theLock:
				theText = "".join(theLine + "\n" for theLine in theLog)
				theLog.clear()
			self.send_text(theText)
		elif theURL.path == "/file":
			self.send_file("")
		elif theURL.path == "/releases":
			self.send_releases(dict(urllib.parse.parse_qsl(theURL.query)).get("name", "DownloadTest.png"))
		elif theURL.path == "/asset":
			self.send_asset()
		elif theURL.path == "/asset-data":
			self.send_file("asset-data ")
		else:
			self.send_error(404)

	def address(self, aPath):
		return "http://127.0.0.1:%d%s" % (self.server.server_address[1], aPath)

	def send_answer(self, aStatus, aType, aBody, someHeaders=()):
		self.send_response(aStatus)
		self.send_header("Content-Type", aType)
		self.send_header("Content-Length", str(len(aBody)))
		self.send_header("Cache-Control", "no-store")
		for theName, theValue in someHeaders:
			self.send_header(theName, theValue)
		self.end_headers()
		self.wfile.write(aBody)

	def send_releases(self, aName):
		#	As GitHub's API answers .../releases:  the newest first, though the program goes by the dates.
		def Asset(aFileName, aPath, aState="uploaded"):
			return {"name": aFileName, "state": aState, "browser_download_url": self.address(aPath)}
		with theLock:
			theMode = theState["releases"]
			theLog.append("releases " + theMode)
		if theMode == "slow":
			time.sleep(3.0)
		if theMode == "error":
			self.send_answer(403, "application/json; charset=utf-8",
				json.dumps({"message": "API rate limit exceeded for 127.0.0.1."}).encode("utf-8"))
			return
		if theMode == "badjson":
			self.send_answer(200, "application/json; charset=utf-8", b"[{\"tag_name\": \"v6.3.11\", \"assets\": [")
			return
		theReleases = [
			{"tag_name": "v6.4-draft", "draft": True, "published_at": None,
				"assets": [Asset(aName, "/draft-asset")]},
			{"tag_name": "v6.3.12", "draft": False, "published_at": "2027-01-20T12:00:00Z",
				"assets": [Asset("CurvedSpacesDeepTiling-6.3.12.zip", "/other")]},
			{"tag_name": "v6.3.11", "draft": False, "published_at": "2027-01-05T12:00:00Z",
				"assets": [Asset("CurvedSpacesDeepTiling-6.3.11.zip", "/other"), Asset(aName, "/asset")]},
			{"tag_name": "v6.3.11-try", "draft": False, "published_at": "2027-01-04T12:00:00Z",
				"assets": [Asset(aName, "/half-uploaded", "starter")]},
			{"tag_name": "v6.2", "draft": False, "published_at": "2026-12-10T12:00:00Z",
				"assets": [Asset(aName, "/old-asset")]}]
		if theMode == "none":
			for theRelease in theReleases:
				theRelease["assets"] = [a for a in theRelease["assets"] if a["name"] != aName]
		self.send_answer(200, "application/json; charset=utf-8", json.dumps(theReleases).encode("utf-8"))

	def send_asset(self):
		with theLock:
			theMode = theState["asset"]
			theLog.append("asset %s range=%s" % (theMode, self.headers.get("Range")))
		if theMode == "ok":
			self.send_answer(302, "text/plain; charset=utf-8", b"", [("Location", self.address("/asset-data"))])
		elif theMode == "wrong":
			with open(sys.argv[1], "rb") as theFile:
				theData = bytearray(theFile.read())
			theData[len(theData) // 2] ^= 0xFF
			self.send_answer(200, "image/png", bytes(theData), [("ETag", '"wrong"')])
		else:
			self.send_answer(404 if theMode == "missing" else 500, "text/plain; charset=utf-8", b"")

	def send_file(self, aPrefix):
		with open(sys.argv[1], "rb") as theFile:
			theData = theFile.read()
		theLength = len(theData)
		with theLock:
			theETag = '"' + theState["etag"] + '"'
			theRanges = theState["ranges"]
			theBreak, theState["break"] = theState["break"], None
			theStall, theState["stall"] = theState["stall"], None
			theFail, theState["fail"] = theState["fail"], None
			theRate = theState["rate"]
		theRange = self.headers.get("Range")
		theIfRange = self.headers.get("If-Range")
		theFirst = 0
		theStatus = 200
		if theRange is not None and theRanges and (theIfRange is None or theIfRange == theETag):
			#	only the form the program sends, "bytes=<first>-"
			if theRange.startswith("bytes=") and theRange.endswith("-") and theRange[6:-1].isdigit():
				theFirst = int(theRange[6:-1])
				theStatus = 206 if theFirst < theLength else 416
		if theFail is not None:
			theStatus = theFail
		with theLock:
			theLog.append("%srange=%s if-range=%s status=%d" % (aPrefix, theRange, theIfRange, theStatus))

		if theFail is not None:
			self.send_answer(theFail, "text/plain; charset=utf-8", b"")
			return
		if theStatus == 416:
			self.send_response(416)
			self.send_header("Content-Range", "bytes */%d" % theLength)
			self.send_header("Content-Length", "0")
			self.end_headers()
			return
		self.send_response(theStatus)
		self.send_header("Content-Type", "image/png")
		self.send_header("Accept-Ranges", "bytes" if theRanges else "none")
		self.send_header("ETag", theETag)
		self.send_header("Last-Modified", email.utils.formatdate(1765584000, usegmt=True))
		self.send_header("Cache-Control", "no-store")
		if theStatus == 206:
			self.send_header("Content-Range", "bytes %d-%d/%d" % (theFirst, theLength - 1, theLength))
		self.send_header("Content-Length", str(theLength - theFirst))
		self.end_headers()

		theBody = theData[theFirst:]
		theLimit = len(theBody)
		if theBreak is not None:
			theLimit = min(theLimit, theBreak)
		if theStall is not None:
			theLimit = min(theLimit, theStall)
		theStart = time.monotonic()
		theSent = 0
		try:
			while theSent < theLimit:
				theCount = min(CHUNK, theLimit - theSent)
				self.wfile.write(theBody[theSent:theSent + theCount])
				theSent += theCount
				if theRate > 0.0:
					theWait = theStart + theSent / theRate - time.monotonic()
					if theWait > 0.0:
						time.sleep(theWait)
			self.wfile.flush()
			if theStall is not None:
				time.sleep(20.0)
			if theSent < len(theBody):
				#	the connection ends before the answer's length:  as when the network fails.  After a
				#	break, a second's wait first lets the client take in the bytes sent, which macOS may
				#	otherwise drop when the connection ends (test 10 found it on GitHub's Mac).
				if theBreak is not None:
					time.sleep(1.0)
				self.close_connection = True
				self.connection.shutdown(socket.SHUT_RDWR)
		except (BrokenPipeError, ConnectionResetError, OSError):
			self.close_connection = True


def main():
	if len(sys.argv) != 2 or not os.path.isfile(sys.argv[1]):
		sys.stderr.write("usage:  python3 -I download-test-server.py <file>\n")
		return 2
	theServer = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
	theServer.daemon_threads = True
	threading.Thread(target=theServer.serve_forever, daemon=True).start()
	print("port %d" % theServer.server_address[1], flush=True)
	sys.stdin.read()	#	until the test closes it
	theServer.shutdown()
	return 0


if __name__ == "__main__":
	sys.exit(main())
