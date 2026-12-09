"""Repère les liens de téléchargement publiés par le Complexe du Roi Fahd.

Ce script ne télécharge aucun texte coranique : il enregistre seulement les
pages d'origine et la liste des liens qu'elles contiennent, pour choisir les
fichiers officiels à importer (voir sources.json).
"""
import html.parser
import json
import pathlib
import sys
import urllib.parse
import urllib.request

PAGES = [
    "https://qurancomplex.gov.sa/en/techquran/dev/",
    "https://qurancomplex.gov.sa/techquran/dev/",
    "https://qurancomplex.gov.sa/en/?p=2127",
    "https://fonts.qurancomplex.gov.sa/",
    "https://fonts.qurancomplex.gov.sa/wp02/en/?p=1239",
    "https://tanzil.net/download/",
    "https://tanzil.net/docs/download",
]
UA = "Mozilla/5.0 (X11; Linux x86_64) imtidad-import/1.0"


class Links(html.parser.HTMLParser):
    def __init__(self):
        super().__init__()
        self.links = []
        self._href = None
        self._text = []

    def handle_starttag(self, tag, attrs):
        if tag == "a":
            self._href = dict(attrs).get("href")
            self._text = []

    def handle_data(self, data):
        if self._href is not None:
            self._text.append(data.strip())

    def handle_endtag(self, tag):
        if tag == "a" and self._href is not None:
            self.links.append((self._href, " ".join(t for t in self._text if t)))
            self._href = None


def main(out_dir):
    out = pathlib.Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    report = []
    for i, url in enumerate(PAGES):
        entry = {"page": url}
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=60) as r:
                body = r.read()
                entry["status"] = r.status
                entry["final_url"] = r.geturl()
        except Exception as e:  # noqa: BLE001
            entry["error"] = repr(e)
            report.append(entry)
            continue
        (out / f"page{i}.html").write_bytes(body)
        p = Links()
        p.feed(body.decode("utf-8", "replace"))
        entry["links"] = [
            {"href": urllib.parse.urljoin(entry["final_url"], h), "text": t}
            for h, t in p.links
        ]
        report.append(entry)
    (out / "links.json").write_text(
        json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8"
    )


if __name__ == "__main__":
    main(sys.argv[1])
