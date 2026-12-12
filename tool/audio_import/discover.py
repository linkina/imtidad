"""Repère les récitations proposées par le Complexe Roi Fahd (licence
d'usage libre dans les applications) et leurs copies verset par verset.

Usage : python -I tool/audio_import/discover.py <dossier de sortie>

Enregistre les pages telles quelles (HTML brut) et la liste des liens
trouvés, pour qu'on choisisse les récitateurs. Rien n'est téléchargé
d'autre que ces pages.
"""
import json
import re
import sys
import urllib.parse
import urllib.request
from pathlib import Path

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)

START = [
    'https://qurancomplex.gov.sa/quran-audios/',
    'https://qurancomplex.gov.sa/en/quran-audios/',
    'https://qurancomplex.gov.sa/en/?p=3979',
    'https://qurancomplex.gov.sa/?p=3979',
    'https://qurancomplex.gov.sa/en/category/kfgqpc-quran-audio/',
    'https://qurancomplex.gov.sa/category/kfgqpc-quran-audio/',
    'https://audio.qurancomplex.gov.sa/site/index.php?Lang=en',
    'https://audio.qurancomplex.gov.sa/site/',
    'https://everyayah.com/data/',
    'https://everyayah.com/data/warsh/',
    'https://everyayah.com/recitations_ayat.html',
]
CRAWL = ('qurancomplex.gov.sa',)
MAX_PAGES = 80


def get(url):
    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.read(), r.headers.get_content_type()


seen, queue, report = set(), list(START), []
while queue and len(seen) < MAX_PAGES:
    url = queue.pop(0)
    if url in seen:
        continue
    seen.add(url)
    try:
        body, ctype = get(url)
    except Exception as e:  # noqa: BLE001
        report.append({'url': url, 'error': str(e)})
        continue
    name = re.sub(r'[^A-Za-z0-9]+', '_', url)[:150] + '.html'
    (out / name).write_bytes(body)
    text = body.decode('utf-8', 'replace')
    links = sorted({
        urllib.parse.urljoin(url, h)
        for h in re.findall(r'(?:href|src)=["\']([^"\']+)', text)
    })
    report.append({'url': url, 'file': name, 'type': ctype, 'links': links})
    for link in links:
        host = urllib.parse.urlparse(link).netloc
        if (any(host.endswith(c) for c in CRAWL)
                and re.search(r'audio|recit|moratal|warsh|hafs|reader|sound|'
                              r'%D8|index\.php|quran-audios|files', link, re.I)
                and not re.search(r'\.(mp3|zip|jpg|png|css|js|pdf)(\?|$)',
                                  link, re.I)):
            queue.append(link.split('#')[0])

(out / 'report.json').write_text(
    json.dumps(report, ensure_ascii=False, indent=1), encoding='utf-8')
print(len(report), 'pages')

# Vérifie que les adresses verset par verset prévues répondent.
CHECK = [
    'https://verses.quran.foundation/Alafasy/mp3/002255.mp3',
    'https://verses.quran.foundation/Husary/mp3/002255.mp3',
    'https://verses.quran.foundation/Husary/Muallim/mp3/002255.mp3',
    'https://verses.quran.com/Alafasy/mp3/002255.mp3',
    'https://verses.quran.com/Husary/mp3/002255.mp3',
    'https://everyayah.com/data/warsh/warsh_ibrahim_aldosary_128kbps/002253.mp3',
    'https://everyayah.com/data/warsh/warsh_yassin_al_jazaery_64kbps/002253.mp3',
]
checks = []
for url in CHECK:
    try:
        req = urllib.request.Request(url, method='HEAD',
                                     headers={'User-Agent': 'Mozilla/5.0'})
        with urllib.request.urlopen(req, timeout=30) as r:
            checks.append({'url': url, 'status': r.status,
                           'type': r.headers.get('Content-Type'),
                           'length': r.headers.get('Content-Length')})
    except Exception as e:  # noqa: BLE001
        checks.append({'url': url, 'error': str(e)})
(out / 'checks.json').write_text(json.dumps(checks, indent=1), encoding='utf-8')

# Liste publique des récitations de Quran.com (chemins des fichiers).
for i, url in enumerate([
    'https://api.quran.com/api/v4/resources/recitations',
    'https://api.quran.com/api/v4/recitations/6/by_ayah/2:255',
    'https://api.quran.com/api/v4/recitations/12/by_ayah/2:255',
]):
    try:
        body, _ = get(url)
        (out / f'quran_com_{i}.json').write_bytes(body)
    except Exception as e:  # noqa: BLE001
        (out / f'quran_com_{i}.json').write_text(json.dumps({'error': str(e)}))
