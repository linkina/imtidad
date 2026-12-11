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

## Fichiers de contrôle (tests uniquement, pas dans l'app)

- Texte Uthmani de Tanzil : `test/fixtures/tanzil/quran-uthmani.txt`
- Métadonnées Tanzil (versets par sourate) : `test/fixtures/tanzil/quran-data.xml`

Tanzil Project, https://tanzil.net, licence Creative Commons Attribution 3.0.

## Tests automatiques

| Test | Ce qui est vérifié |
| --- | --- |
| `test/quran/integrity_test.dart` | Empreinte des archives = celle publiée par le Complexe ; fichiers de l'app identiques à ceux des archives ; manifeste à jour |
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
