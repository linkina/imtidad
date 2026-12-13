# Imtidad – امتداد

App Coran (wird, hifz, adhkar, siyam) en Flutter, Android d'abord.
Le cahier des charges est dans [docs/cahier-des-charges.md](docs/cahier-des-charges.md).
Les dates hégiriennes officielles par pays se saisissent comme expliqué dans [docs/hijri-officiel.md](docs/hijri-officiel.md).

## Règle absolue

Aucun texte coranique ni dhikr n'est tapé, corrigé ou généré dans ce dépôt.
Le texte vient uniquement des fichiers officiels du Complexe du Roi Fahd,
importés sans modification par le workflow « Import du texte officiel »,
avec leur empreinte SHA-256 dans `third_party/MANIFEST.json`.
Détails et tests : [docs/sources.md](docs/sources.md).

Seule exception, validée par la propriétaire du projet le 13 déc. 2026 :
le du'a des dix dernières nuits, « اللهم إنك عفو تحب العفو فاعف عني »
(rapporté par At-Tirmidhi, n° 3513, d'après Aïcha), affiché dans le défi
Laylat al-Qadr (`lib/src/challenges/laylat_qadr.dart`).

## Fabrication

- Chaque pull request : analyse, tests et APK de test (onglet Actions de GitHub).
- Branche `main` : en plus, l'AAB pour le Play Store.
- Signature pour le Play Store : [docs/signature-android.md](docs/signature-android.md).
