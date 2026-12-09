"""Compte les versets par sourate dans un document Word officiel du KFGQPC.

Implémentation indépendante du lecteur Dart de l'app (lib/src/quran) : elle
sert à produire la référence test/fixtures/warsh_verse_counts.json, que les
tests de l'app comparent ensuite au résultat du lecteur Dart.
Le script ne fait que compter les marqueurs de fin de verset (U+06DD).

Usage : python -I tool/quran_import/count_verses.py chemin/vers/fichier.docx
"""
import json
import re
import sys
import xml.etree.ElementTree as ET
import zipfile

W = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"
MARK = re.compile(" ۝([٠-٩]+)")


def counts(docx_path):
    with zipfile.ZipFile(docx_path) as z:
        root = ET.fromstring(z.read("word/document.xml"))
    result = []
    for p in root.find(W + "body").iter(W + "p"):
        text = "".join(t.text or "" for t in p.iter(W + "t"))
        for m in MARK.finditer(text):
            n = int("".join(str(ord(c) - 0x660) for c in m.group(1)))
            if n == 1:
                result.append(0)
            if n != result[-1] + 1:
                raise SystemExit(f"numérotation inattendue : {n}")
            result[-1] = n
    return result


if __name__ == "__main__":
    c = counts(sys.argv[1])
    print(json.dumps({"suras": len(c), "total": sum(c), "counts": c}))
