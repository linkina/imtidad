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
    # 'alafasy': 'https://verses.quran.foundation/Alafasy/mp3/',
}
ITEMS = ['002285', '002286', '002287', '018105', '018110', '018111', '056096', '056097', '056099', '001001', '001007', '106004', '106005']
out = []
for name, base in BASES.items():
    for it in ITEMS:
        url = f'{base}{it}.mp3'
        rec = {'reciter': name, 'url': url}
        try:
            req = urllib.request.Request(url, headers={'User-Agent': UA})
            with urllib.request.urlopen(req, timeout=30) as r:
                data = r.read()
                head = data[:16]
                nz = next((i for i, b in enumerate(data) if b), -1)
                rec.update(first_nonzero=nz,
                           at_nonzero=data[nz:nz + 8].hex() if nz >= 0 else '')
                rec.update(status=r.status, type=r.headers.get('Content-Type'),
                           length=r.headers.get('Content-Length'),
                           final=r.geturl(), head=head.hex())
        except Exception as e:  # noqa
            rec['error'] = repr(e)
        out.append(rec)
p = Path(sys.argv[1])
p.parent.mkdir(parents=True, exist_ok=True)
p.write_text(json.dumps(out, indent=1))
