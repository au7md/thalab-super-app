#!/usr/bin/env python3
"""Check the six calm streams the app actually ships.

The religious-radio corner was deleted; what remains is the
calm-streams tab in recitations: Quran Radio from Cairo via
RadioJar first, then five thematic QuranGo streams. This
checker mirrors `kTawashihRadios` in
lib/features/rafiq/recitations_catalog.dart exactly -- no
catalog fetch, no stations the app does not show.

Streams are checked with a bounded GET (HEAD does not work
for the Cairo stream: it redirects 302 to a RadioJar node).
Only the first bytes are read, then the connection closes.
The Cairo https URL redirects to an http RadioJar node, so
http is allowed for radiojar.com hosts only -- the same
cleartext exception as the app's network security config.
"""

import ipaddress
import socket
import urllib.error
import urllib.request
from urllib.parse import urlparse

TIMEOUT_SECONDS = 12
READ_LIMIT = 4096

# (name, url) -- keep in sync with kTawashihRadios.
STREAMS = (
    (
        "Quran Radio from Cairo (RadioJar)",
        "https://stream.radiojar.com/8s5u5tpdtwzuv",
    ),
    ("Morning Athkar (QuranGo)", "https://backup.qurango.net/radio/athkar_sabah"),
    ("Evening Athkar (QuranGo)", "https://backup.qurango.net/radio/athkar_masa"),
    ("Ruqyah (QuranGo)", "https://backup.qurango.net/radio/roqiah"),
    ("Eid Takbeers (QuranGo)", "https://backup.qurango.net/radio/eid"),
    ("Quran Radio Mix (QuranGo)", "https://backup.qurango.net/radio/mix"),
)


def is_allowed_stream_url(url):
    try:
        parsed = urlparse(url)
        port = parsed.port
    except ValueError:
        return False
    host = parsed.hostname
    if host is None or parsed.username or parsed.password:
        return False
    if host == "backup.qurango.net":
        return parsed.scheme == "https" and port in (None, 443)
    if host == "radiojar.com" or host.endswith(".radiojar.com"):
        # https entry point, http redirect node (app exception).
        return (parsed.scheme, port) in (
            ("https", None),
            ("https", 443),
            ("http", None),
            ("http", 80),
        )
    return False


def has_only_public_addresses(hostname):
    addresses = socket.getaddrinfo(hostname, 443, type=socket.SOCK_STREAM)
    return bool(addresses) and all(
        ipaddress.ip_address(address[4][0]).is_global for address in addresses
    )


def is_safe_stream_url(url):
    if not is_allowed_stream_url(url):
        return False
    try:
        return has_only_public_addresses(urlparse(url).hostname)
    except OSError:
        return False


class SafeRedirectHandler(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, file_pointer, code, message, headers, url):
        if not is_safe_stream_url(url):
            raise urllib.error.HTTPError(
                url, code, "Unsafe stream redirect", headers, file_pointer
            )
        return super().redirect_request(
            request, file_pointer, code, message, headers, url
        )


OPENER = urllib.request.build_opener(SafeRedirectHandler)


def check(url):
    if not is_safe_stream_url(url):
        raise ValueError(f"URL is not an allowed stream URL: {url}")
    request = urllib.request.Request(
        url,
        method="GET",
        headers={
            "User-Agent": "ThalabStreamLinkCheck/1.0",
            "Range": f"bytes=0-{READ_LIMIT - 1}",
        },
    )
    with OPENER.open(request, timeout=TIMEOUT_SECONDS) as response:
        if response.status not in (200, 206):
            raise urllib.error.HTTPError(
                url, response.status, "HTTP error", response.headers, None
            )
        content_type = response.headers.get_content_type()
        first = response.read(READ_LIMIT)
        if not first:
            raise ValueError("empty stream body")
        return response.status, content_type, len(first)


def main():
    passed = failed = 0
    for name, url in STREAMS:
        try:
            status, content_type, read = check(url)
            passed += 1
            print(f"PASS: {name}: {url} [{status} {content_type} {read}B]")
        except (OSError, ValueError, urllib.error.URLError) as error:
            failed += 1
            print(f"FAIL: {name}: {url}: {error}")
    print(f"Checked: {len(STREAMS)}; passed: {passed}; failed: {failed}.")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
