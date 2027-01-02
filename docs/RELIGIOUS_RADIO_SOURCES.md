# Calm-stream sources and verification status

The religious-radio corner was deleted permanently. What remains is the
«بثوث هادئة» (calm streams) tab inside recitations, with exactly **six**
live streams, defined in `kTawashihRadios`
(`lib/features/rafiq/recitations_catalog.dart`):

| Stream | Source | Stream URL |
| --- | --- | --- |
| إذاعة القرآن الكريم من القاهرة | RadioJar | `https://stream.radiojar.com/8s5u5tpdtwzuv` |
| أذكار الصباح | QuranGo | `https://backup.qurango.net/radio/athkar_sabah` |
| أذكار المساء | QuranGo | `https://backup.qurango.net/radio/athkar_masa` |
| الرقية الشرعية | QuranGo | `https://backup.qurango.net/radio/roqiah` |
| تكبيرات العيد | QuranGo | `https://backup.qurango.net/radio/eid` |
| إذاعة متنوعة | QuranGo | `https://backup.qurango.net/radio/mix` |

The Cairo URL is https but redirects (302) to an http RadioJar node, so
the app's network security config allows cleartext for `radiojar.com`
domains only. The five QuranGo streams are thematic live radio from the
MP3Quran/QuranGo catalog (`https://www.mp3quran.net/api/v3/radios?language=ar`);
they are not attributed to individual performers, and no individual
tawashih tracks are shown before source and rights verification. No audio
is bundled, and live streams offer no download.

The stream checker is `python3 tools/check_radio_streams.py`. It checks
exactly these six URLs with a bounded GET (HEAD does not work for the
Cairo stream), follows redirects only to allowed hosts
(`backup.qurango.net` over https; `radiojar.com` over https/http, the
same exception as the app), reads only the first bytes, and reports
checked/passed/failed counts. A DNS failure in a restricted environment
does not establish that a stream is unavailable. Live verification on
2027-01-01: all six answered 200 audio/mpeg to a bounded GET.

**Published schedules: 0 verified.** No station schedule is published or
verified, so the app truthfully shows «بث متواصل» (continuous broadcast)
rather than invented programs or times. The MP3Quran source is
`https://www.mp3quran.net/`; its rights statement is
`https://www.mp3quran.net/ar/privacy`.
