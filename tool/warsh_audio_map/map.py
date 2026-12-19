"""Correspondance des versets Warsh avec les fichiers audio numérotés en Hafs.

Les récitations Warsh d'EveryAyah sont découpées et numérotées selon le
compte Hafs (Al-Baqara : 286 fichiers pour 285 versets Warsh). On aligne
les deux textes officiels du Complexe Roi Fahd (lettres de base seulement)
et, pour chaque verset Hafs, on cherche le verset Warsh où il commence.

Usage : python -I map.py hafs.json warsh.json sortie.dart
(hafs.json et warsh.json viennent de dump.dart.)

Aucun texte n'est écrit dans la sortie : seulement des numéros de versets.
"""
import difflib
import json
import sys

H = json.load(open(sys.argv[1], encoding='utf-8'))
W = json.load(open(sys.argv[2], encoding='utf-8'))
assert sum(map(len, H)) == 6236 and sum(map(len, W)) == 6214

# Formes de lettres ramenées à une seule (alif, ta marbuta, ya, lettres
# maghrébines de la police Warsh) pour comparer les squelettes.
SAME = {'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا', 'ة': 'ه', 'ى': 'ي',
        'ؤ': 'و', 'ئ': 'ي', 'ڡ': 'ف', 'ٯ': 'ق', 'ں': 'ن', 'ک': 'ك',
        'ی': 'ي', 'ے': 'ي', 'ۑ': 'ي'}
# Police Warsh : formes d'alif (U+0870 à U+0882) ramenées à l'alif.
SAME.update({chr(c): 'ا' for c in range(0x870, 0x883)})


def skeleton(t):
    out = (SAME.get(c, c) for c in t)
    return ''.join(c for c in out if 'آ' <= c <= 'ي' and c != 'ـ')


def bounds(verses):
    b, s = [0], ''
    for v in verses:
        s += skeleton(v)
        b.append(len(s))
    return s, b


lines = []
close = []  # coupures au milieu, avec la distance au début le plus proche
TOLERANCE = 6
for si, (hv, wv) in enumerate(zip(H, W), start=1):
    hs, hb = bounds(hv)
    ws, wb = bounds(wv)
    blocks = difflib.SequenceMatcher(None, hs, ws, autojunk=False) \
        .get_matching_blocks()

    def to_warsh(p):
        for a, b, n in blocks:
            if a <= p < a + n:
                return b + (p - a)
        return next((b for a, b, n in blocks if a > p), len(ws))

    files = [[] for _ in wv]
    for j in range(len(hv)):
        p = to_warsh(hb[j])
        # Début d'un verset Warsh à quelques lettres près (variantes de
        # lecture) : même début. Sinon, le verset Hafs commence au milieu.
        near = min(range(len(wv)), key=lambda k: abs(wb[k] - p))
        if abs(wb[near] - p) <= TOLERANCE:
            w = near
        else:
            w = max(k for k in range(len(wv)) if wb[k] <= p)
            close.append((si, j + 1, abs(wb[near] - p)))
        files[w].append(j + 1)
    flat = [f for fs in files for f in fs]
    assert flat == list(range(1, len(hv) + 1)), si
    if len(hv) == len(wv) and all(f == [k + 1] for k, f in enumerate(files)):
        continue
    lines.append(f'  {si}: {json.dumps(files, separators=(",", ":"))},')

print('coupures', len(close), 'plus proches :', sorted(close, key=lambda c: c[2])[:8])
with open(sys.argv[3], 'w', encoding='utf-8') as f:
    f.write('''// Généré par tool/warsh_audio_map/map.py : ne pas modifier à la main.
//
// Sourates où les versets Warsh et les fichiers audio (compte Hafs) ne
// tombent pas pareil. Pour chaque verset Warsh : les fichiers Hafs qui
// commencent dans ce verset (liste vide = suite du fichier précédent).
// Les autres sourates : verset n = fichier n.
const Map<int, List<List<int>>> warshHafsAudioFiles = {
''')
    f.write('\n'.join(lines) + '\n};\n')
