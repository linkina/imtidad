"""Vérifie les longueurs de docs/store/fiche-play.md (limites Google Play)."""
import pathlib, re, sys
text = pathlib.Path(__file__).resolve().parents[2].joinpath('docs/store/fiche-play.md').read_text(encoding='utf-8')
limits = {'App name': 30, 'Short description': 80, 'Full description': 4000}
ok = True
for lang in re.split(r'\n## ', text)[1:4]:
    name = lang.splitlines()[0]
    for field, lim in limits.items():
        m = re.search(rf'### {field}\n(.*?)(?=\n### |\n---|\Z)', lang, re.S)
        n = len(m.group(1).strip())
        flag = 'OK' if n <= lim else 'TROP LONG'
        ok &= n <= lim
        print(f'{name[:20]:20} {field:18} {n:5}/{lim} {flag}')
sys.exit(0 if ok else 1)
