# Religious radio sources and verification status

The live catalog is the official MP3Quran v3 Arabic radios endpoint:
`https://www.mp3quran.net/api/v3/radios?language=ar`. Its stream URLs use
`https://backup.qurango.net/radio/<slug>`. The application accepts that exact
radio path (with an optional trailing slash) and only HTTPS
streams hosted on `backup.qurango.net`, `mp3quran.net`, or an
`mp3quran.net` subdomain. It does not bundle audio.

The app embeds **51 station records** from the catalog's verified name/slug
list so stations and bundles are available offline. The list contains 37 Quran
stations, 4 adhkar/ruqya stations, 8 lessons/faith-content stations, and 2
Haramain stations. On a successful fetch, live records replace matching seed
records by stream slug and additional records are added. When fetch fails, the
seed list is merged with any valid cached catalog. Seed artwork is drawn in
the app; existing reciter photos are reused where a station name matches, with
credits in `docs/sources/RECITER_PHOTOS.md`.

The stream checker is `python3 tools/check_radio_streams.py`. It checks all
seed URLs even if the API is unreachable, then checks additional allowed URLs
from a successful live catalog response. It reports checked/passed/failed
counts. A DNS/API failure means the live list could not be refreshed; failures
resolving the stream host do not establish that a stream is unavailable.
The latest run in this restricted environment attempted **51** seed URLs and
reported **0 passed / 51 failed** because DNS resolution for
`backup.qurango.net` was unavailable; the API host was likewise unresolvable.

The following requested broadcasters remain excluded because no direct stream
URL was verified:

| Station | Official station page | Status |
| --- | --- | --- |
| إذاعة القرآن الكريم من القاهرة | https://misrquran.gov.eg/ | Direct stream URL not verified. |
| إذاعة القرآن الكريم (السعودية) | https://sbctv.sba.sa/Channel-%D8%A5%D8%B0%D8%A7%D8%B9%D8%A9-%D8%A7%D9%84%D9%82%D8%B1%D8%A7%D9%86-%D8%A7%D9%84%D9%83%D8%B1%D9%8A%D9%85-6 | Direct stream URL not verified. |
| إذاعة نداء الإسلام | https://aloula.sba.sa/live/nidaalislamadio | Direct stream URL not verified. |

**Published schedules: 0 verified.** The per-station weekly
`publishedRadioSchedules` model supports future sourced schedules. Until one
is published and verified, there is no schedule tab, and the station guide
truthfully shows “بث متواصل” rather than invented programs or times.
Bundles are small curated selections by catalog slug (Fajr, Ramadan,
adhkar/ruqya, Haramain, lessons), not whole categories repeated. Cached
records whose source URL is not an MP3Quran host are rejected. The MP3Quran source is
`https://www.mp3quran.net/`; its rights statement is
`https://www.mp3quran.net/ar/privacy`.
