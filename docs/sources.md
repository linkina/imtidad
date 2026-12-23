# Sources du texte coranique

Règle absolue : aucun texte coranique ni dhikr n'est tapé, corrigé ou généré
dans ce dépôt. Tout vient des fichiers ci-dessous, copiés octet pour octet.

## Fichiers officiels (Complexe du Roi Fahd, Médine)

Page officielle : https://qurancomplex.gov.sa/fonts (onglet des riwayas).

| Riwaya | Archive officielle | Version | SHA-256 publié par le Complexe |
| --- | --- | --- | --- |
| Hafs | https://qurancomplex.gov.sa/files/fonts/hafs-3.0.zip | 3.0 | `DB6329E4…F95C29` |
| Warsh | https://qurancomplex.gov.sa/files/fonts/warsh-3.0.zip | 3.0 | `E5D46D18…FB0777` |

Chaque archive contient la police officielle (.ttf) et le document Word
officiel avec le texte complet du Coran pour la riwaya. Ils sont copiés sans
modification dans l'app :

- `assets/quran/hafs/kfgqpc-hafs-3.0.docx`, `assets/fonts/kfgqpc-hafs-3.0.ttf`
- `assets/quran/warsh/kfgqpc-warsh-3.0.docx`, `assets/fonts/kfgqpc-warsh-3.0.ttf`

Les archives d'origine sont gardées dans `third_party/kfgqpc/` et toutes les
empreintes sont dans `third_party/MANIFEST.json`.

### Comment l'app lit le texte

`lib/src/quran/kfgqpc_document.dart` lit le document Word et le découpe aux
marqueurs officiels de fin de verset (۝ + numéro). Aucun caractère n'est
changé : le lecteur vérifie que recoller les versets redonne exactement
chaque paragraphe du document, sinon il s'arrête avec une erreur. Les sauts
de page du document donnent la page du mushaf (1 à 604).

## Fichiers Tanzil

- Texte Uthmani de Tanzil (tests uniquement) : `test/fixtures/tanzil/quran-uthmani.txt`
- Métadonnées Tanzil : `assets/quran/tanzil/quran-data.xml`. Les tests s'en
  servent pour le nombre de versets par sourate. L'app s'en sert pour les
  quarts de hizb qui commencent une sourate.

## Juz' et hizb

- Hafs : les 240 quarts de hizb sont les 199 versets du texte officiel qui
  portent le signe ۞, plus les 41 quarts que Tanzil fait commencer au début
  d'une sourate. Un juz' = 8 quarts. Seul écart avec Tanzil : le quart qui
  commence en 15:49 dans le texte officiel (Tanzil indique 15:50). Le texte
  officiel l'emporte.
- Warsh : le texte officiel marque 435 huitièmes de hizb sur 480. Les 44
  autres tombent au début d'une sourate, sans signe. Ils doivent être
  vérifiés dans un mushaf Warsh imprimé avant d'être ajoutés. En attendant,
  l'app ne propose pas la navigation par juz' et hizb en Warsh.

Tanzil Project, https://tanzil.net, licence Creative Commons Attribution 3.0.

## Versets similaires (متشابهات)

Source : https://github.com/Waqar144/Quran_Mutashabihat_Data, licence CC0 1.0,
commit `7b259fc7`, copiée dans `tool/mutashabihat/source.json`. Elle contient
seulement des numéros de versets (compte Hafs), aucun texte. Elle n'est pas
exhaustive.

`tool/mutashabihat/build.py` écrit `lib/src/quran/similar_verses.g.dart`. Pour
Warsh, il reporte les numéros en alignant les deux textes officiels. Six paires
sans aucun mot commun sont laissées de côté, en attente de relecture : 7:116 et
26:44, 9:41 et 9:88, 9:56 et 9:96, 10:75 et 27:14, 38:26 et 68:33, 52:24 et
56:19 (numéros Hafs).

## Tests automatiques

| Test | Ce qui est vérifié |
| --- | --- |
| `test/quran/integrity_test.dart` | Empreinte des archives = celle publiée par le Complexe ; fichiers de l'app identiques à ceux des archives ; manifeste à jour |
| `test/quran/divisions_test.dart` | Quarts de hizb Hafs = signes ۞ officiels + débuts de sourate ; accord avec Tanzil sauf 15:49 ; juz' identiques à Tanzil |
| `test/quran/pages_test.dart` | Chaque page 1 à 604 a au moins un début de verset ; les pages redonnent tous les versets dans l'ordre |
| `test/text_tools_test.dart` | Recherche : chaque verset est retrouvé par ses propres mots, voyelles ignorées |
| `test/wird_store_test.dart` | Wird : pages, juz', hizb, série de jours, khatma, sauvegarde ; marque-pages |
| `test/quran/verse_count_test.dart` | 114 sourates ; 6236 versets en Hafs, 6214 en Warsh ; versets par sourate (Hafs : Tanzil ; Warsh : référence à valider) ; numérotation continue ; pages 1 à 604 |
| `test/quran/tanzil_comparison_test.dart` | Hafs comparé à Tanzil, lettres de base, mot par mot ; les écarts doivent correspondre à la liste revue |
| `test/quran/quran_repository_test.dart` | L'app charge bien les fichiers officiels depuis ses assets |

## À faire valider par un relecteur

1. `test/fixtures/tanzil_hafs_differences.json` : 2 écarts d'écriture entre
   le texte officiel Hafs et Tanzil (2:72 et 15:7).
2. `test/fixtures/warsh_verse_counts.json` : nombre de versets par sourate en
   Warsh, relevé dans le document officiel (pas de source indépendante
   équivalente à Tanzil pour Warsh).
3. La comparaison Warsh avec le Mushaf Mohammadi est prévue plus tard.

## Licence

Le site du Complexe indique « جميع الحقوق محفوظة ». Les conditions connues
des polices interdisent de les modifier et de les vendre. Aucune licence
écrite n'a été trouvée pour l'usage du texte dans une app : une autorisation
écrite du Complexe est conseillée avant la publication sur le Play Store.

## Mettre à jour les fichiers

Modifier `tool/quran_import/sources.json` (adresse, version, empreinte
publiée) sur une branche, puis écrire `fetch` suivi d'un numéro dans
`tool/quran_import/REQUEST` : le workflow « Import du texte officiel »
télécharge les fichiers, vérifie l'empreinte et les ajoute à la branche.

## Heures de prière et villes

- Calcul sur le téléphone avec [adhan_dart](https://pub.dev/packages/adhan_dart)
  (licence MIT). Méthode choisie selon le pays (Maroc : Ministère des Habous,
  Fajr 19°, Isha 17°, ajustements de la bibliothèque), modifiable dans les
  réglages, avec ajustements de ±30 minutes par prière.
- Liste des villes : `assets/geo/cities.json`, construite par
  `tool/cities/build_cities.py` (workflow « Import du texte officiel », mode
  `cities`) à partir de GeoNames (www.geonames.org), licence CC BY 4.0 :
  villes de plus de 15 000 habitants au Maroc, de plus de 100 000 ailleurs,
  noms arabes tirés des noms alternatifs marqués « ar ».
- Vérifié le 11/12/2026 par Sarah : heures du 12/12/2026 de 7 villes du Maroc à 1 minute près du calendrier officiel des Habous (`test/fixtures/habous_2026-12-12.json`, testé par `test/prayer/prayer_times_test.dart`).
