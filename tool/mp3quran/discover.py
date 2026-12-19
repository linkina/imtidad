"""Récupère depuis l'API de MP3Quran.net la liste des lectures avec
minutages par verset et les récitateurs, puis des minutages témoins.
Enregistre les réponses JSON telles quelles (aucun audio téléchargé)."""
import json
import sys
import urllib.request
from pathlib import Path

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
UA = 'Mozilla/5.0 (Linux; Android 14) Imtidad'


def get(url):
    req = urllib.request.Request(url, headers={'User-Agent': UA})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read())


reads = get('https://mp3quran.net/api/v3/ayat_timing/reads')
(out / 'reads.json').write_text(json.dumps(reads, ensure_ascii=False, indent=1))
for lang in ('ar', 'eng'):
    rec = get(f'https://mp3quran.net/api/v3/reciters?language={lang}')
    (out / f'reciters_{lang}.json').write_text(
        json.dumps(rec, ensure_ascii=False, indent=1))
riw = get('https://mp3quran.net/api/v3/riwayat?language=ar')
(out / 'riwayat.json').write_text(json.dumps(riw, ensure_ascii=False, indent=1))

samples = {}
for r in reads:
    rid = r.get('id')
    for s in (1, 2, 18, 56, 112):
        try:
            samples[f'{rid}:{s}'] = get(
                f'https://mp3quran.net/api/v3/ayat_timing?surah={s}&read={rid}')
        except Exception as e:  # noqa
            samples[f'{rid}:{s}'] = repr(e)
    try:
        samples[f'{rid}:soar'] = get(
            f'https://mp3quran.net/api/v3/ayat_timing/soar?read={rid}')
    except Exception as e:  # noqa
        samples[f'{rid}:soar'] = repr(e)
(out / 'samples.json').write_text(json.dumps(samples, ensure_ascii=False))
