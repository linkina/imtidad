"""Construit assets/geo/cities.json à partir de GeoNames (CC BY 4.0).

Source : https://download.geonames.org/export/dump/cities15000.zip
(villes de plus de 15 000 habitants). On garde toutes les villes du Maroc
et, ailleurs, celles de plus de 100 000 habitants.

Chaque ville : [nom, nom arabe (ou ""), pays, latitude, longitude, fuseau].
Le nom arabe vient, dans l'ordre : de noms_ar.json (relu à la main), des noms
alternatifs GeoNames marqués « ar » (le nom préféré s'il existe, sinon le
premier qui n'est ni historique ni familier), puis, dans les pays
arabophones, d'un nom GeoNames en lettres arabes sans langue indiquée.
"""
import csv
import hashlib
import io
import json
import pathlib
import re
import sys
import unicodedata
import urllib.request
import zipfile

URL = "https://download.geonames.org/export/dump/cities15000.zip"
ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/geo/cities.json"


ALT_URL = "https://download.geonames.org/export/dump/alternateNamesV2.zip"
ARABIC_COUNTRIES = set("MA DZ TN LY EG MR SD SA AE QA KW BH OM YE JO SY LB IQ PS".split())
# Noms relus à la main, pour les villes que GeoNames n'a pas en arabe.
MANUAL = pathlib.Path(__file__).with_name("noms_ar.json")


def download(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": "imtidad-import/1.0"})
    return urllib.request.urlopen(req, timeout=120).read()


def arabic_names() -> dict:
    """geonameid -> nom arabe (préféré, sinon le premier ni historique ni familier)."""
    best = {}
    z = zipfile.ZipFile(io.BytesIO(download(ALT_URL)))
    with z.open("alternateNamesV2.txt") as lines:
        for line in io.TextIOWrapper(lines, encoding="utf-8"):
            f = line.rstrip("\n").split("\t")
            if len(f) < 8 or f[2] != "ar" or not is_arabic(clean(f[3])):
                continue
            gid, name = f[1], clean(f[3])
            preferred, colloquial, historic = f[4] == "1", f[6] == "1", f[7] == "1"
            if colloquial or historic:
                continue
            old = best.get(gid)
            if old is None or (preferred and not old[0]):
                best[gid] = (preferred, name)
    return {k: v[1] for k, v in best.items()}


def clean(name: str) -> str:
    """Sans marques de direction, sans voyelles ni précision après la virgule."""
    name = unicodedata.normalize("NFKC", name).replace("\u0671", "\u0627")
    name = re.sub(r"[\u200b-\u200f\u202a-\u202e\u064b-\u0652\u0670\u0640]", "", name)
    return name.split("،")[0].strip()


def is_arabic(name: str) -> bool:
    """Lettres arabes seulement (ni persan, ni ourdou, ni latin)."""
    return bool(re.fullmatch(r"[\u0621-\u063a\u0641-\u064a ()-]+", name))


def untagged_arabic(country: str, alternates: str) -> str:
    """Nom en lettres arabes sans langue indiquée, dans un pays arabophone."""
    if country not in ARABIC_COUNTRIES:
        return ""
    return next((n for n in map(clean, alternates.split(",")) if is_arabic(n)), "")


def main() -> None:
    data = download(URL)
    ar = arabic_names()
    manual = json.loads(MANUAL.read_text(encoding="utf-8"))
    z = zipfile.ZipFile(io.BytesIO(data))
    rows = z.read("cities15000.txt").decode("utf-8")
    cities = []
    csv.field_size_limit(sys.maxsize)
    for r in csv.reader(io.StringIO(rows), delimiter="\t", quoting=csv.QUOTE_NONE):
        gid, name, lat, lon, cc, pop, tz = r[0], r[1], r[4], r[5], r[8], r[14], r[17]
        if cc != "MA" and int(pop or 0) < 100000:
            continue
        name_ar = manual.get(f"{cc}/{name}") or ar.get(gid) or untagged_arabic(cc, r[3])
        cities.append([name, name_ar, cc, round(float(lat), 4), round(float(lon), 4), tz, int(pop or 0)])
    cities.sort(key=lambda c: -c[6])
    out = {
        "source": URL,
        "license": "GeoNames, CC BY 4.0 (https://www.geonames.org)",
        "arabic_names": ALT_URL,
        "sha256": hashlib.sha256(data).hexdigest(),
        "fields": ["name", "name_ar", "country", "lat", "lon", "timezone"],
        "cities": [c[:6] for c in cities],
    }
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"{len(cities)} villes")


if __name__ == "__main__":
    main()
