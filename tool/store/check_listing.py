"""Vérifie les longueurs des fiches Google Play et App Store."""
import pathlib, re, sys
store = pathlib.Path(__file__).resolve().parents[2] / 'docs/store'
sheets = {
    'fiche-play.md': {'App name': 30, 'Short description': 80, 'Full description': 4000},
    'fiche-app-store.md': {'Name': 30, 'Subtitle': 30, 'Promotional Text': 170,
                           'Keywords': 100, 'Description': 4000},
}
ok = True
for sheet, limits in sheets.items():
    text = (store / sheet).read_text(encoding='utf-8')
    print(sheet)
    for lang in re.split(r'\n## ', text)[1:4]:
        name = lang.splitlines()[0]
        for field, lim in limits.items():
            m = re.search(rf'### {field}\n(.*?)(?=\n### |\n---|\Z)', lang, re.S)
            value = m.group(1).strip()
            # Apple compte les mots-clés en octets.
            n = len(value.encode('utf-8')) if field == 'Keywords' else len(value)
            flag = 'OK' if n <= lim else 'TROP LONG'
            ok &= n <= lim
            print(f'{name[:20]:20} {field:18} {n:5}/{lim} {flag}')
sys.exit(0 if ok else 1)
