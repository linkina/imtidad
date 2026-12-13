"""Repère les adhans proposés par AlAdhan (Islamic Network) et les
télécharge tels quels, pour qu'on les écoute et qu'on choisisse.

Usage : python -I tool/adhan_import/discover.py <dossier de sortie>

Enregistre la page du lecteur, les scripts qu'elle charge, la liste des
fichiers audio trouvés (nom, taille, SHA-256) et les fichiers eux-mêmes.
Rien n'est modifié.
"""
import hashlib
import json
import re
import sys
import urllib.parse
import urllib.request
from pathlib import Path

out = Path(sys.argv[1])
(out / 'audio').mkdir(parents=True, exist_ok=True)

PAGES = [
    'https://aladhan.com/play/Rabat/Morocco',
    'https://aladhan.com/play/Makkah/Saudi%20Arabia',
    'https://aladhan.com/play',
]
CDN = 'https://cdn.aladhan.com/audio/adhans/'


def get(url):
    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
    with urllib.request.urlopen(req, timeout=60) as r:
        return r.read()


texts = {}
for i, url in enumerate(PAGES):
    try:
        html = get(url).decode('utf-8', 'replace')
    except Exception as e:  # noqa: BLE001
        texts[url] = f'ERREUR {e}'
        continue
    (out / f'page{i}.html').write_text(html, encoding='utf-8')
    texts[url] = html
    for src in re.findall(r'<script[^>]+src="([^"]+)"', html):
        full = urllib.parse.urljoin(url, src)
        if 'aladhan' not in full or full in texts:
            continue
        try:
            js = get(full).decode('utf-8', 'replace')
            texts[full] = js
            name = re.sub(r'[^A-Za-z0-9._-]', '_', full)[-80:]
            (out / f'script_{name}.txt').write_text(js, encoding='utf-8')
        except Exception as e:  # noqa: BLE001
            texts[full] = f'ERREUR {e}'

found = set()
for t in texts.values():
    for m in re.findall(r'(?:https?:)?//cdn\.aladhan\.com/audio/[^"\'\s)]+\.mp3', t):
        found.add(urllib.parse.urljoin('https:', m))
    for m in re.findall(r'adhans/([A-Za-z0-9_-]+\.mp3)', t):
        found.add(CDN + m)

# Libellés du menu (option value -> texte).
labels = {}
for t in texts.values():
    for v, label in re.findall(r'<option[^>]*value="([^"]*)"[^>]*>([^<]+)</option>', t):
        labels[v] = label.strip()

files = []
for url in sorted(found):
    try:
        data = get(url)
    except Exception as e:  # noqa: BLE001
        files.append({'url': url, 'error': str(e)})
        continue
    name = url.rsplit('/', 1)[-1]
    (out / 'audio' / name).write_bytes(data)
    files.append({
        'url': url,
        'file': f'audio/{name}',
        'bytes': len(data),
        'sha256': hashlib.sha256(data).hexdigest(),
    })

(out / 'report.json').write_text(
    json.dumps({'labels': labels, 'files': files}, ensure_ascii=False, indent=2),
    encoding='utf-8',
)
print(json.dumps({'labels': labels, 'ok': [f['file'] for f in files if 'file' in f]}, ensure_ascii=False, indent=2))
