"""Construit lib/src/audio/mp3quran_reciters.g.dart à partir des réponses
de l'API MP3Quran enregistrées par discover.py.

(samples.json, gros, n'est pas gardé dans le dépôt : relancer discover.py.)

Gardés : lectures Hafs ou Warsh avec minutages pour les 114 sourates, dont
les minutages témoins (sourates 1, 2, 18, 56, 112) suivent exactement la
numérotation de la riwaya (contrôle refait dans l'app à chaque sourate).
"""
import json
import sys
from pathlib import Path

d = Path(sys.argv[1])
reads = json.loads((d / 'reads.json').read_text())
samples = json.loads((d / 'samples.json').read_text())
eng = json.loads((d / 'reciters_eng.json').read_text())['reciters']
ar = json.loads((d / 'reciters_ar.json').read_text())['reciters']
by_server, style_ar = {}, {}
for r in eng:
    for m in r['moshaf']:
        by_server[m['server'].rstrip('/')] = (r['name'].strip(), m['name'].strip())
for r in ar:
    for m in r['moshaf']:
        style_ar[m['server'].rstrip('/')] = m['name'].split(' - ')[-1].strip()

COUNTS = {
    'hafs': {1: 7, 2: 286, 18: 110, 56: 96, 112: 4},
    'warsh': {1: 7, 2: 285, 18: 105, 56: 99, 112: 4},
}


def riwaya(name):
    if name.startswith('حفص'):
        return 'hafs'
    if name.startswith('ورش'):
        return 'warsh'
    return None


def esc(s):
    return s.replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$')


rows, skipped = [], []
for r in reads:
    rw = riwaya(r['rewaya'].strip())
    if rw is None:
        continue
    if r['soar_count'] != 114:
        skipped.append((r['id'], r['name'], 'incomplet'))
        continue
    ok = True
    for s, n in COUNTS[rw].items():
        v = samples.get(f"{r['id']}:{s}")
        nums = [e['ayah'] for e in v if e['ayah'] > 0] if isinstance(v, list) else []
        if nums != list(range(1, n + 1)):
            ok = False
    if not ok:
        skipped.append((r['id'], r['name'], 'numérotation'))
        continue
    server = r['folder_url'].rstrip('/')
    latin, moshaf = by_server.get(server, ('', ''))
    rows.append((rw, r['name'].strip(), latin or r['name'].strip(), server, r['id']))

# Même récitateur plusieurs fois (mujawwad, mu'allim…) : on précise le style.
names = [(r[0], r[1]) for r in rows]
for i, (rw, a, la, server, rid) in enumerate(rows):
    if names.count((rw, a)) > 1:
        st_en = by_server.get(server, ('', ''))[1].split(' - ')[-1].strip()
        rows[i] = (rw, f'{a} ({style_ar.get(server, "")})',
                   f'{la} ({st_en})' if st_en else la, server, rid)
rows.sort(key=lambda x: (x[0], x[1]))
out = [
    '// Généré par tool/mp3quran/build_list.py : ne pas modifier à la main.',
    '//',
    '// Lectures de MP3Quran.net avec minutages par verset (114 sourates).',
    '// (riwaya, nom arabe, nom latin, dossier des sourates, id des minutages)',
    "import '../quran/quran_repository.dart';",
    '',
    'const mp3QuranReads = <(Riwaya, String, String, String, int)>[',
]
for rw, ar, la, server, rid in rows:
    out.append(f"  (Riwaya.{rw}, '{esc(ar)}', '{esc(la)}', '{server}', {rid}),")
out.append('];')
Path(sys.argv[2]).write_text('\n'.join(out) + '\n')
print(len(rows), 'gardées ;', sum(1 for r in rows if r[0] == 'warsh'), 'Warsh')
for s in skipped:
    print('écartée', *s)
