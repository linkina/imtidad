"""Liens entre versets similaires (متشابهات), pour Hafs et pour Warsh.

Source : https://github.com/Waqar144/Quran_Mutashabihat_Data (CC0), commit
7b259fc73669701695df1e9902215972255a18ee, copiée dans source.json. Elle donne
des numéros absolus de versets (compte Hafs, à partir de 0), sans texte.

Pour Warsh, les numéros sont reportés en alignant, mot à mot, les deux textes
officiels du Complexe Roi Fahd.

Usage : python -I build.py hafs.json warsh.json sortie.dart
(hafs.json et warsh.json viennent de tool/warsh_audio_map/dump.dart.)

Aucun texte n'est écrit dans la sortie : seulement des numéros de versets.
"""
import collections
import difflib
import json
import pathlib
import sys

H = json.load(open(sys.argv[1], encoding='utf-8'))
W = json.load(open(sys.argv[2], encoding='utf-8'))
assert sum(map(len, H)) == 6236 and sum(map(len, W)) == 6214

# Lettres ramenées à une seule forme, pour comparer seulement.
SAME = {'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا', 'ة': 'ه', 'ى': 'ي',
        'ؤ': 'و', 'ئ': 'ي', 'ڡ': 'ف', 'ٯ': 'ق', 'ں': 'ن', 'ک': 'ك',
        'ی': 'ي', 'ے': 'ي', 'ۑ': 'ي'}
SAME.update({chr(c): 'ا' for c in range(0x870, 0x883)})


def words(t):
    """Mots réduits à leurs lettres, sans alif ni hamza."""
    out = []
    for w in t.split():
        w = (SAME.get(c, c) for c in w)
        w = ''.join(c for c in w if 'ء' <= c <= 'ي' and c not in 'ـاء')
        if w:
            out.append(w)
    return out


def matcher(a, b):
    return difflib.SequenceMatcher(None, a, b, autojunk=False)


hafs = [words(v) for s in H for v in s]
warsh = [words(v) for s in W for v in s]


def common_run(texts, a, b):
    """Plus longue suite de mots communs entre deux passages."""
    x = [w for i in range(a[0], a[1] + 1) for w in texts[i]]
    y = [w for i in range(b[0], b[1] + 1) for w in texts[i]]
    return matcher(x, y).find_longest_match().size


# Verset Hafs -> versets Warsh qui portent au moins un cinquième de ses mots.
to_warsh = {}
h0 = w0 = 0
for hs, ws in zip(H, W):
    hw = [(i, w) for i in range(h0, h0 + len(hs)) for w in hafs[i]]
    ww = [(i, w) for i in range(w0, w0 + len(ws)) for w in warsh[i]]
    seen = collections.defaultdict(collections.Counter)
    for a, b, n in matcher([w for _, w in hw],
                           [w for _, w in ww]).get_matching_blocks():
        for k in range(n):
            seen[hw[a + k][0]][ww[b + k][0]] += 1
    for i, c in seen.items():
        to_warsh[i] = [j for j, n in c.items() if 5 * n >= sum(c.values())]
    h0 += len(hs)
    w0 += len(ws)


def passage(ayah):
    a = ayah if isinstance(ayah, list) else [ayah]
    assert a == list(range(a[0], a[0] + len(a))), a
    return a[0], a[-1]


def warsh_passage(p):
    js = [j for i in range(p[0], p[1] + 1) for j in to_warsh[i]]
    return min(js), max(js)


def trim(p, other):
    """Retire, aux bords d'un verset Hafs coupé en deux en Warsh, la partie
    sans aucune suite de deux mots commune avec l'autre passage."""
    a, b = p
    if common_run(warsh, p, other) < 2:
        return p
    while a < b and common_run(warsh, (a, a), other) < 2:
        a += 1
    while a < b and common_run(warsh, (b, b), other) < 2:
        b -= 1
    return a, b


source = json.load(open(pathlib.Path(__file__).with_name('source.json')))
hafs_links, warsh_links, rejected = set(), set(), set()
for juz in source.values():
    for entry in juz:
        a = passage(entry['src']['ayah'])
        for m in entry['muts']:
            b = passage(m['ayah'])
            link = tuple(sorted((a, b)))
            # Aucun mot commun : lien par le sens, laissé de côté tant que
            # Sarah ne l'a pas relu.
            if common_run(hafs, a, b) == 0:
                rejected.add(link)
                continue
            assert a[1] < b[0] or b[1] < a[0], link
            hafs_links.add(link)
            x, y = warsh_passage(a), warsh_passage(b)
            if x[1] - x[0] > a[1] - a[0]:
                x = trim(x, y)
            if y[1] - y[0] > b[1] - b[0]:
                y = trim(y, x)
            if x[1] < y[0] or y[1] < x[0]:
                warsh_links.add(tuple(sorted((x, y))))
            else:
                print('Warsh, même verset :', a, b, '->', x, y)


def tidy(links):
    """Retire un lien contenu dans un lien plus large."""
    def inside(p, q):
        return q[0] <= p[0] and p[1] <= q[1]
    return sorted(
        l for l in links
        if not any(k != l and inside(l[0], k[0]) and inside(l[1], k[1])
                   for k in links))


def ref(suras, i):
    for s, v in enumerate(suras, start=1):
        if i < len(v):
            return f'{s}:{i + 1}'
        i -= len(v)


print('écartés :', ', '.join(f'{ref(H, a[0])}–{ref(H, b[0])}'
                             for a, b in sorted(rejected)))
with open(sys.argv[3], 'w', encoding='utf-8') as f:
    f.write('''// Généré par tool/mutashabihat/build.py : ne pas modifier à la main.
//
// Versets similaires, d'après Quran_Mutashabihat_Data de Waqar144 (CC0).
// Quatre nombres par lien : premier et dernier verset d'un passage, premier
// et dernier verset du passage similaire (index global à partir de 0).
''')
    for name, links in (('hafs', tidy(hafs_links)), ('warsh', tidy(warsh_links))):
        n = {i for l in links for p in l for i in range(p[0], p[1] + 1)}
        print(name, len(links), 'liens,', len(n), 'versets')
        f.write(f'const {name}SimilarLinks = <int>[\n')
        for a, b in links:
            f.write(f'  {a[0]}, {a[1]}, {b[0]}, {b[1]}, //\n')
        f.write('];\n')
