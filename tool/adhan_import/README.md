# Adhans (AlAdhan / Islamic Network)

Choix de Sarah (2026-12-13) : adhans d'AlAdhan. Le forum d'Islamic Network
les dit « domaine public », les droits restant aux muezzins.

- `discover.py` (mode `adhan-discover` du workflow d'import) télécharge la
  liste et les fichiers ; `discovery/report.json` garde URL, taille et
  SHA-256 des originaux (les mp3 ne sont pas versionnés).
- Dans l'app (`android/app/src/main/res/raw/`), chaque fichier est converti
  en Ogg Vorbis mono (`ffmpeg -ac 1 -c:a libvorbis -q:a 2`) :
  a4 → adhan_alafasy_dubai, a11 → adhan_zahrani, fajr/f2 → fajr_zahrani.
- Gardés par Sarah après écoute (2026-12-13) : Mishary Alafasy (Dubaï) et
  Mansour Al-Zahrani, + adhan du Fajr d'Al-Zahrani. Les autres (a1, a2, a7,
  a9, fajr/f1) ont été retirés pour ne pas alourdir l'app.
- a3 (« Karl Jenkins' Mass for Peace ») est exclu : extrait d'une œuvre
  commerciale.
- Les sons `rappel_*` (cloche, goutte, bip) sont créés pour Imtidad
  (synthèse, aucun droit tiers) par `tool/sons/make_sounds.py`. Garder leurs
  noms : le son d'un canal Android est fixé à sa création, mais le contenu
  du fichier, lui, peut changer.
