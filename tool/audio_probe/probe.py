"""Diagnostic temporaire : chaque fichier (compte Hafs) des récitations
Warsh existe-t-il et commence-t-il comme un MP3 ? Résumé seulement."""
import json
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

UA = ('Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36')
BASES = {
    'dosary': 'https://everyayah.com/data/warsh/warsh_ibrahim_aldosary_128kbps/',
    'jazairi': 'https://everyayah.com/data/warsh/warsh_yassin_al_jazaery_64kbps/',
}
COUNTS = json.loads(Path(__file__).with_name('hafs_counts.json').read_text())


def mp3(head):
    i = 0
    while i < len(head) and head[i] == 0:
        i += 1
    h = head[i:]
    return len(h) >= 3 and (h[:3] == b'ID3' or (h[0] == 0xFF and h[1] & 0xE0 == 0xE0))


def check(url):
    for _ in range(3):
        try:
            req = urllib.request.Request(url, headers={'User-Agent': UA, 'Range': 'bytes=0-4095'})
            with urllib.request.urlopen(req, timeout=30) as r:
                return 'ok' if mp3(r.read(4096)) else 'invalide'
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return '404'
            err = f'HTTP {e.code}'
        except Exception as e:  # noqa
            err = type(e).__name__
    return err


out = {}
for name, base in BASES.items():
    urls = []
    for s, n in enumerate(COUNTS, start=1):
        for v in range(1, n + 2):  # n + 1 : le fichier après le dernier doit manquer
            urls.append((s, v, n, f'{base}{s:03d}{v:03d}.mp3'))
    with ThreadPoolExecutor(12) as ex:
        res = list(ex.map(lambda u: check(u[3]), urls))
    bad, extra = [], []
    for (s, v, n, _), r in zip(urls, res):
        if v <= n and r != 'ok':
            bad.append(f'{s}:{v} {r}')
        if v == n + 1 and r != '404':
            extra.append(f'{s}:{v} {r}')
    out[name] = {'checked': len(urls), 'bad': bad, 'extra_after_last': extra}
Path(sys.argv[1]).write_text(json.dumps(out, indent=1, ensure_ascii=False))
