#!/usr/bin/env python3
"""Fetch the official MP3Quran radio catalog and check each published stream."""

import json
import ipaddress
import socket
import sys
import urllib.error
import urllib.request
from urllib.parse import urlparse

CATALOG_URL = "https://mp3quran.net/api/v3/radios?language=ar"
TIMEOUT_SECONDS = 12


def is_allowed_mp3quran_url(url):
    try:
        parsed = urlparse(url)
        port = parsed.port
    except ValueError:
        return False
    if (
        parsed.scheme != "https"
        or not parsed.hostname
        or parsed.username
        or parsed.password
        or (port is not None and port != 443)
        or not (
            parsed.hostname == "mp3quran.net"
            or parsed.hostname.endswith(".mp3quran.net")
        )
    ):
        return False
    return True


def has_only_public_addresses(hostname):
    addresses = socket.getaddrinfo(hostname, 443, type=socket.SOCK_STREAM)
    return bool(addresses) and all(
        ipaddress.ip_address(address[4][0]).is_global for address in addresses
    )


def is_safe_mp3quran_url(url):
    if not is_allowed_mp3quran_url(url):
        return False
    try:
        return has_only_public_addresses(urlparse(url).hostname)
    except OSError:
        return False


class SafeRedirectHandler(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, file_pointer, code, message, headers, url):
        if not is_safe_mp3quran_url(url):
            raise urllib.error.HTTPError(
                url, code, "Unsafe radio-stream redirect", headers, file_pointer
            )
        return super().redirect_request(
            request, file_pointer, code, message, headers, url
        )


OPENER = urllib.request.build_opener(SafeRedirectHandler)


def fetch(url, method="GET", ranged=False):
    if not is_allowed_mp3quran_url(url):
        raise ValueError(f"URL is not an allowed public MP3Quran HTTPS URL: {url}")
    if not has_only_public_addresses(urlparse(url).hostname):
        raise ValueError(f"URL resolved to a non-public address: {url}")
    headers = {"User-Agent": "ThalabRadioLinkCheck/1.0"}
    if ranged:
        headers["Range"] = "bytes=0-0"
    request = urllib.request.Request(
        url,
        method=method,
        headers=headers,
    )
    return OPENER.open(request, timeout=TIMEOUT_SECONDS)


def main():
    try:
        with fetch(CATALOG_URL) as response:
            payload = json.loads(response.read())
    except (OSError, ValueError, urllib.error.URLError) as error:
        print(f"Catalog fetch failed; no stream URLs checked: {error}", file=sys.stderr)
        print("Checked: 0; passed: 0; failed: 0; catalog unavailable.")
        return 2

    records = payload.get("radios", []) if isinstance(payload, dict) else []
    checked = passed = failed = 0
    for record in records:
        if not isinstance(record, dict):
            continue
        url = record.get("url")
        name = record.get("name", "(unnamed)")
        if not isinstance(url, str) or not is_allowed_mp3quran_url(url):
            print(f"EXCLUDED: {name}: URL is not an allowed public MP3Quran HTTPS URL")
            continue
        checked += 1
        try:
            try:
                response = fetch(url, method="HEAD")
            except urllib.error.HTTPError as error:
                if error.code not in (400, 403, 405, 501):
                    raise
                response = fetch(url, ranged=True)
            with response:
                if response.status >= 400:
                    raise urllib.error.HTTPError(
                        url, response.status, "HTTP error", response.headers, None
                    )
            passed += 1
            print(f"PASS: {name}: {url}")
        except (OSError, urllib.error.URLError) as error:
            failed += 1
            print(f"FAIL: {name}: {url}: {error}")
    print(f"Checked: {checked}; passed: {passed}; failed: {failed}.")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
