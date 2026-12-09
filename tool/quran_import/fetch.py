"""Télécharge les fichiers listés dans sources.json, sans aucune modification.

Pour chaque source :
- téléchargement depuis l'adresse officielle ;
- si l'empreinte SHA-256 publiée par l'éditeur est connue (« sha256 »), le
  fichier doit lui correspondre exactement, sinon l'import échoue ;
- le fichier est enregistré tel quel (« dest ») et, pour une archive zip,
  son contenu est extrait tel quel (« extract_to ») ;
- chaque fichier enregistré est noté dans le manifeste avec son empreinte.

Aucun texte n'est lu, converti ou réécrit par ce script.
"""
import datetime
import hashlib
import json
import pathlib
import sys
import urllib.request
import zipfile

UA = "Mozilla/5.0 (X11; Linux x86_64) imtidad-import/1.0"
ROOT = pathlib.Path(__file__).resolve().parents[2]


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def download(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=120) as r:
        return r.read()


def main(sources_path: str) -> None:
    config = json.loads(pathlib.Path(sources_path).read_text(encoding="utf-8"))
    manifest_path = ROOT / config["manifest"]
    now = datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds")
    manifest = {"generated_by": "tool/quran_import/fetch.py", "sources": []}
    for src in config["sources"]:
        data = download(src["url"])
        digest = sha256(data)
        expected = src.get("sha256")
        if expected and digest.lower() != expected.lower():
            sys.exit(
                f"ERREUR : {src['url']} a l'empreinte {digest}, "
                f"différente de l'empreinte publiée {expected}."
            )
        entry = {
            "id": src["id"],
            "publisher": src["publisher"],
            "url": src["url"],
            "page": src.get("page"),
            "version": src.get("version"),
            "downloaded_at": now,
            "sha256": digest,
            "sha256_published_by_source": bool(expected),
            "size": len(data),
            "files": [],
        }
        if "dest" in src:
            dest = ROOT / src["dest"]
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(data)
            entry["dest"] = src["dest"]
        if "extract_to" in src:
            out = ROOT / src["extract_to"]
            out.mkdir(parents=True, exist_ok=True)
            tmp = ROOT / ".import-tmp.zip"
            tmp.write_bytes(data)
            with zipfile.ZipFile(tmp) as z:
                for info in z.infolist():
                    if info.is_dir():
                        continue
                    name = info.filename
                    # Noms de fichiers arabes encodés en cp437 dans certains zip.
                    if not info.flag_bits & 0x800:
                        try:
                            name = name.encode("cp437").decode("utf-8")
                        except UnicodeError:
                            pass
                    target = (out / name).resolve()
                    if out.resolve() not in target.parents:
                        sys.exit(f"ERREUR : chemin suspect dans l'archive : {name}")
                    content = z.read(info)
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(content)
                    entry["files"].append(
                        {
                            "path": str(target.relative_to(ROOT)),
                            "sha256": sha256(content),
                            "size": len(content),
                        }
                    )
            tmp.unlink()
        manifest["sources"].append(entry)
        print(f"OK {src['id']} {digest}")
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )


if __name__ == "__main__":
    main(sys.argv[1])
