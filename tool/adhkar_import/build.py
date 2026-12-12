"""Construit assets/adhkar/morning_evening.json depuis la base ouverte
Seen-Arabic/Morning-And-Evening-Adhkar-DB (licence MIT).

Usage : python3 -I tool/adhkar_import/build.py <dossier du dépôt cloné> <commit>

Aucun texte n'est modifié : chaque champ est recopié tel quel. Seul ajout :
pour les adhkar qui sont des versets, la référence (sourate, versets) qui
permet à l'app d'afficher le texte officiel du Complexe Roi Fahd.
"""
import json
import sys
from pathlib import Path

repo = Path(sys.argv[1])
commit = sys.argv[2]
ar = json.loads((repo / 'ar.json').read_text(encoding='utf-8'))
en = json.loads((repo / 'en.json').read_text(encoding='utf-8'))
assert len(ar) == len(en) == 34

# order -> (sourate, versets Hafs, versets Warsh) ; None = toute la sourate.
# Vérifié dans les deux documents officiels : en Warsh, Ayat al-Kursi est
# coupé en deux versets (2:253-254) et al-Baqara a 285 versets.
QURAN = {2: (2, [255, 255], [253, 254]), 3: (2, [285, 286], [284, 285]),
         4: (112, None, None), 5: (113, None, None), 6: (114, None, None)}

items = []
for a, e in zip(ar, en):
    assert a['order'] == e['order'] and a['content'] == e['content']
    item = {
        'id': a['order'],
        'type': a['type'],
        'count': a['count'],
        'ar': a['content'],
        'en': e['translation'],
        'translit': e['transliteration'],
        'count_ar': a['count_description'],
        'count_en': e['count_description'],
        'fadl_ar': a['fadl'],
        'fadl_en': e['fadl'],
        'source_ar': a['source'],
        'source_en': e['source'],
    }
    q = QURAN.get(a['order'])
    if q:
        sura, hafs, warsh = q
        item['quran'] = {'sura': sura, 'hafs': hafs, 'warsh': warsh}
        # Formule d'introduction (isti'adha) telle qu'écrite dans la base,
        # avant le début des versets « ﴿ ».
        if '﴿' in a['content']:
            item['intro_ar'] = a['content'].split('﴿')[0].strip()
    items.append(item)

out = {
    'source': 'https://github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB',
    'commit': commit,
    'license': 'MIT',
    'items': items,
}
dest = Path('assets/adhkar/morning_evening.json')
dest.write_text(json.dumps(out, ensure_ascii=False, indent=1) + '\n',
                encoding='utf-8')
print(dest, len(items))
