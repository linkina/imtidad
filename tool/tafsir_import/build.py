#!/usr/bin/env python3
"""Construit assets/tafsir/ à partir des bases d'origine.

    python3 -I tool/tafsir_import/build.py DOSSIER

DOSSIER contient quran.db (Centre Tafsir) et arabic_moyassar.sqlite,
arabic_mokhtasar.sqlite, french_mokhtasar.sqlite (QuranEnc.com) : adresses et
empreintes dans SOURCES. Les textes sont copiés tels quels. Rien n'est écrit
ni corrigé ici. Les récits gardés sont listés dans selection.json (critères
dans docs/sources.md).
"""

import hashlib
import json
import re
import sqlite3
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/tafsir"

SOURCES = {
    # https://huggingface.co/datasets/tafsircenter/tafsir-mcp-data
    "quran.db": "10e61f615ab5e6a3440e8ecc8ba1dc2273d12cd9048752760fe53a44d191cc27",
    # https://quranenc.com/downloads/sqlite/<nom>.zip
    "arabic_moyassar.sqlite": "fc13633092c980060a7bcf2b558e88bd276df6c801d8de53f96355ee9e6310c8",
    "arabic_mokhtasar.sqlite": "05086b0661250dca6c6cedd6c4503f169d14dc5fef81ae5042418c07817495e0",
    "french_mokhtasar.sqlite": "6b1dbfc6fc7ff3f021d38da921ed5a5eb70c1a44cfe3e49518ca372449214aef",
}

QURANENC = "select sura, aya, translation from translations order by sura, aya"
EDITIONS = {
    "mukhtasar_ar": ("arabic_mokhtasar.sqlite", QURANENC),
    "muyassar_ar": ("arabic_moyassar.sqlite", QURANENC),
    "mukhtasar_fr": ("french_mokhtasar.sqlite", QURANENC),
    "mukhtasar_en": (
        "quran.db",
        "select surahNo, ayahNo, Mukhtasaren from QuranTafseer"
        " order by surahNo, ayahNo",
    ),
}

NOTE = re.compile("¬(.*?)¥", re.S)
MARKS = re.compile("[\u064b-\u065f\u0670\u0640]")


def bare(text):
    """Sans voyelles, pour chercher un mot. Jamais affiché."""
    return MARKS.sub("", text)


def rows(folder, name, query):
    db = sqlite3.connect(f"file:{folder / name}?mode=ro", uri=True)
    try:
        return db.execute(query).fetchall()
    finally:
        db.close()


def write(name, data):
    OUT.mkdir(parents=True, exist_ok=True)
    text = json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    (OUT / f"{name}.json").write_text(text, encoding="utf-8")
    print(name, len(text.encode()) // 1024, "Ko")


def tafsir(folder, name, source, query):
    suras = [[] for _ in range(114)]
    for sura, aya, text in rows(folder, source, query):
        assert aya == len(suras[sura - 1]) + 1, (name, sura, aya)
        assert text and text.strip(), (name, sura, aya)
        suras[sura - 1].append(text)
    assert sum(map(len, suras)) == 6236, name
    write(name, suras)
    return [len(s) for s in suras]


def narrations(folder):
    """Récits numérotés : {numéro: (sourate, premier, dernier, texte, notes)}."""
    found = {}
    query = (
        "select surahNo, ayahNo, nozoolInfo from ayah_content_nozool"
        " order by surahNo, ayahNo"
    )
    for sura, aya, text in rows(folder, "quran.db", query):
        parts = re.split(r"(?m)^\s*(\d+)\s*-\s+", text.replace("\r\n", "\n"))
        header = parts[0]
        for i in range(1, len(parts), 2):
            body, after = parts[i + 1], ""
            # Après la dernière note peut venir l'en-tête du verset suivant.
            end = body.rfind("¥")
            head = re.search(r"(?m)^.*تعالى", bare(body[end + 1 :]))
            if end >= 0 and head:
                cut = end + 1 + body[end + 1 :].find("\n")
                body, after = body[:cut], body[cut:]
            # Numéros de versets écrits dans l'en-tête : « (91) … (93) ».
            verses = [int(n) for n in re.findall(r"\(\s*(\d+)\s*\)", header)]
            first = verses[0] if verses else aya
            last = max([first, *verses])
            notes = [n.strip() for n in NOTE.findall(body)]
            if notes:
                clean = NOTE.sub("", body)
                clean = re.sub(r"[ \t]+", " ", clean)
                clean = re.sub(r" ?\n\s*", "\n", clean).strip()
                clean = re.sub(r"\s+\.$", ".", clean)
                found.setdefault(int(parts[i]), (sura, first, last, clean, notes))
            if after:
                header = after
    return found


def asbab(folder, counts):
    choice = json.loads(
        (Path(__file__).parent / "selection.json").read_text(encoding="utf-8")
    )
    found = narrations(folder)
    result = []
    for basis in ("sahihayn", "jugement"):
        for number in choice[basis]:
            sura, first, last, text, notes = found[number]
            if ref := choice["renvois"].get(str(number)):
                notes = notes + found[ref][4]
            joined = bare(" ".join(notes))
            words = "لبخاري|مسلم" if basis == "sahihayn" else "صحيح|صحح|حسن"
            assert re.search(words, joined), number
            assert 1 <= first <= last <= counts[sura - 1], (number, first, last)
            result.append(
                {
                    "n": number,
                    "s": sura,
                    "a": first,
                    "b": last,
                    "t": text,
                    "g": notes,
                    "k": basis,
                }
            )
    result.sort(key=lambda r: (r["s"], r["a"], r["n"]))
    write("asbab_ar", result)
    print(
        len(found), "récits avec note,", len(result), "gardés,",
        len({(r["s"], v) for r in result for v in range(r["a"], r["b"] + 1)}),
        "versets,", len({r["s"] for r in result}), "sourates",
    )


def main():
    folder = Path(sys.argv[1])
    for name, expected in SOURCES.items():
        digest = hashlib.sha256((folder / name).read_bytes()).hexdigest()
        assert digest == expected, f"{name} : empreinte différente ({digest})"
    counts = None
    for name, (source, query) in EDITIONS.items():
        counts = tafsir(folder, name, source, query)
    asbab(folder, counts)


if __name__ == "__main__":
    main()
