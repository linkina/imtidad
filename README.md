# Imtidad – امتداد

App Coran (wird, hifz, adhkar, siyam) en Flutter, Android d'abord.
Le cahier des charges est dans [docs/cahier-des-charges.md](docs/cahier-des-charges.md).

## Règle absolue

Aucun texte coranique ni dhikr n'est tapé, corrigé ou généré dans ce dépôt.
Le texte vient uniquement des fichiers officiels du Complexe du Roi Fahd,
importés sans modification par le workflow « Import du texte officiel »,
avec leur empreinte SHA-256 dans `assets/quran/MANIFEST.json`.

## Fabrication

- Chaque pull request : analyse, tests et APK de test (onglet Actions de GitHub).
- Branche `main` : en plus, l'AAB pour le Play Store.
