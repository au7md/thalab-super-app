# Religious radio sources and verification status

The app reads radio records from the official MP3Quran v3 Arabic radios
endpoint (`https://mp3quran.net/api/v3/radios?language=ar`). Its published
records provide an ID, station name, and stream URL. The app does not bundle
audio or persist guessed stream addresses. Stations are accepted only when the
API record contains a non-empty ID/name and an HTTPS URL hosted on
`mp3quran.net` or one of its subdomains (Android cleartext traffic is not
enabled in the app, and catalog-provided URLs are restricted to their source
host). The API source is
`https://www.mp3quran.net/`; its rights statement is
`https://www.mp3quran.net/ar/privacy`.

The stream link checker is `python3 tools/check_radio_streams.py`. It fetches
the current catalog and probes every returned stream URL. Run it from a network
that can resolve the API and stream hosts; the command reports the number
checked, passed, and failed. A DNS/API failure means zero streams were checked
and is not evidence that the streams are unavailable.

The following requested stations are excluded until their direct stream URLs
can be retrieved from an official source and live-checked:

| Station | Official station page | Exclusion reason |
| --- | --- | --- |
| إذاعة القرآن الكريم من القاهرة | https://misrquran.gov.eg/ | The official site exposes a live player, but no direct stream URL was retrievable for verification. |
| إذاعة القرآن الكريم (السعودية) | https://sbctv.sba.sa/Channel-%D8%A5%D8%B0%D8%A7%D8%B9%D8%A9-%D8%A7%D9%84%D9%82%D8%B1%D8%A7%D9%86-%D8%A7%D9%84%D9%83%D8%B1%D9%8A%D9%85-6 | The official channel page was identifiable, but its direct stream URL could not be retrieved and live-checked. |
| إذاعة نداء الإسلام | https://aloula.sba.sa/live/nidaalislamadio | The official SBA player page was identifiable, but its direct stream URL could not be retrieved and live-checked. |

No broadcaster schedule was available from the retrieved catalog records.
Accordingly, the schedule is represented by the per-station
`publishedRadioSchedules` map and stations show “Continuous broadcast” until a
real weekly schedule and its source are added. Reciter photographs reuse the
existing app assets and their credits in `docs/sources/RECITER_PHOTOS.md`;
other station and bundle artwork is drawn in-app and does not use external
images.
