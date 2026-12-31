#!/usr/bin/env python3
"""Check the seeded radio streams and any additional live-catalog streams."""

import json
import ipaddress
import socket
import sys
import urllib.error
import urllib.request
from urllib.parse import urlparse

CATALOG_URL = "https://www.mp3quran.net/api/v3/radios?language=ar"
TIMEOUT_SECONDS = 12
SEED_STATIONS = (
    ("إذاعة إبراهيم الأخضر", "ibrahim_akhdar"),
    ("أحمد الطرابلسي", "ahmad_trabulsi"),
    ("أحمد بن علي العجمي", "ahmed_ajmy"),
    ("أحمد حواشي", "ahmed_hawashi"),
    ("أحمد خضر الطرابلسي", "ahmed_khader_tarabulsi"),
    ("أحمد صابر", "ahmed_saber"),
    ("أحمد عامر", "ahmed_amer"),
    ("أحمد نعينع", "ahmed_nauina"),
    ("أذكار الصباح", "athkar_sabah"),
    ("أذكار المساء", "athkar_masa"),
    ("الرقية الشرعية", "roqiah"),
    ("تكبيرات العيد", "eid"),
    ("إذاعة متنوعة", "mix"),
    ("تلاوات خاشعة", "khushu"),
    ("الحرم المكي", "makkah"),
    ("الحرم النبوي", "madinah"),
    ("ترجمة معاني القرآن الكريم", "translation"),
    ("تفسير", "tafsir"),
    ("فتاوى", "fatwa"),
    ("السيرة النبوية", "seera"),
    ("صحيح البخاري", "bukhari"),
    ("صحيح مسلم", "muslim"),
    ("رياض الصالحين", "riyad"),
    ("في ظلال السيرة", "fi_zilal_alsiyra"),
    ("صوتيات منوعة", "sawtiat"),
    ("محمود علي البنا مجود", "mahmoud_ali__albanna_mojawwad"),
    ("محمود علي البنا", "mahmoud_ali__albanna"),
    ("محمد رفعت", "mohammad_refaat"),
    ("محمد صديق المنشاوي", "mohammed_siddiq_alminshawi"),
    ("محمد صديق المنشاوي مجود", "mohammed_siddiq_alminshawi_mojawwad"),
    ("مصطفى إسماعيل", "mostafa_ismaeel"),
    ("عبد الباسط عبد الصمد", "abdulbasit_abdulsamad"),
    ("عبد الباسط عبد الصمد مجود", "abdulbasit_abdulsamad_mojawwad"),
    ("محمود خليل الحصري", "mahmoud_khalil_alhussary"),
    ("محمود خليل الحصري مجود", "mahmoud_khalil_alhussary_mojawwad"),
    ("مشاري راشد العفاسي", "mishary_alafasi"),
    ("ماهر المعيقلي", "maher_almuaiqly"),
    ("سعد الغامدي", "saad_alghamdi"),
    ("عبد الرحمن السديس", "abdulrahman_alsudaes"),
    ("سعود الشريم", "saud_alshuraim"),
    ("خالد الجليل", "khaled_aljaleel"),
    ("ياسر الدوسري", "yasser_aldosari"),
    ("ناصر القطامي", "nasser_alqatami"),
    ("إدريس أبكر", "idrees_abkr"),
    ("فارس عباد", "fares_abbad"),
    ("هزاع البلوشي", "hazza_albalushi"),
    ("علي جابر", "ali_jaber"),
    ("محمد أيوب", "mohammed_ayyub"),
    ("محمد جبريل", "mohamed_gibreel"),
    ("أبو بكر الشاطري", "abu_bakr_alshatri"),
    ("توفيق الصايغ", "tawfeeq_alsayegh"),
)


def is_allowed_radio_url(url):
    try:
        parsed = urlparse(url)
        port = parsed.port
    except ValueError:
        return False
    host = parsed.hostname
    return (
        parsed.scheme == "https"
        and host is not None
        and not parsed.username
        and not parsed.password
        and (port is None or port == 443)
        and (
            host == "backup.qurango.net"
            or host == "mp3quran.net"
            or host.endswith(".mp3quran.net")
        )
    )


def has_only_public_addresses(hostname):
    addresses = socket.getaddrinfo(hostname, 443, type=socket.SOCK_STREAM)
    return bool(addresses) and all(
        ipaddress.ip_address(address[4][0]).is_global for address in addresses
    )


def is_safe_radio_url(url):
    if not is_allowed_radio_url(url):
        return False
    try:
        return has_only_public_addresses(urlparse(url).hostname)
    except OSError:
        return False


class SafeRedirectHandler(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, file_pointer, code, message, headers, url):
        if not is_safe_radio_url(url):
            raise urllib.error.HTTPError(
                url, code, "Unsafe radio-stream redirect", headers, file_pointer
            )
        return super().redirect_request(
            request, file_pointer, code, message, headers, url
        )


OPENER = urllib.request.build_opener(SafeRedirectHandler)


def fetch(url, method="GET", ranged=False):
    if not is_allowed_radio_url(url):
        raise ValueError(f"URL is not an allowed HTTPS radio URL: {url}")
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
    targets = {
        f"https://backup.qurango.net/radio/{slug}": name
        for name, slug in SEED_STATIONS
    }
    try:
        with fetch(CATALOG_URL) as response:
            payload = json.loads(response.read())
    except (OSError, ValueError, urllib.error.URLError) as error:
        print(
            f"Catalog fetch failed; continuing with seed URLs: {error}",
            file=sys.stderr,
        )
        payload = {}

    records = payload.get("radios", []) if isinstance(payload, dict) else []
    for record in records:
        if not isinstance(record, dict):
            continue
        url = record.get("url")
        if isinstance(url, str) and is_allowed_radio_url(url):
            targets.setdefault(url, record.get("name", "(unnamed)"))

    checked = passed = failed = 0
    for url, name in targets.items():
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
