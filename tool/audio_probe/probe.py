"""Diagnostic : ce que renvoient les serveurs des récitations (statut,
en-têtes, 16 premiers octets). Rien n'est gardé d'autre que ce résumé."""
import json
import sys
import urllib.request
from pathlib import Path

UA = ('Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36')
BASES = {
    'dosary': 'https://everyayah.com/data/warsh/warsh_ibrahim_aldosary_128kbps/',
    'jazairi': 'https://everyayah.com/data/warsh/warsh_yassin_al_jazaery_64kbps/',
    'alafasy': 'https://verses.quran.foundation/Alafasy/mp3/',
}
ITEMS = ['001001', '001007', '002001', '002002', '002100', '002285',
         '002286', '036001', '114006']
out = []
for name, base in BASES.items():
    for it in ITEMS:
        url = f'{base}{it}.mp3'
        rec = {'reciter': name, 'url': url}
        try:
            req = urllib.request.Request(url, headers={'User-Agent': UA})
            with urllib.request.urlopen(req, timeout=30) as r:
                head = r.read(16)
                rec.update(status=r.status, type=r.headers.get('Content-Type'),
                           length=r.headers.get('Content-Length'),
                           final=r.geturl(), head=head.hex())
        except Exception as e:  # noqa
            rec['error'] = repr(e)
        out.append(rec)
p = Path(sys.argv[1])
p.parent.mkdir(parents=True, exist_ok=True)
p.write_text(json.dumps(out, indent=1))
