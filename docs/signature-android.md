# Clé de signature Android (Play Store)

Le Play Store n'accepte que des fichiers AAB signés avec ta clé d'envoi
(« upload key »). Cette clé t'appartient : elle ne doit jamais être mise
dans le dépôt. GitHub Actions l'utilise via les « secrets » du dépôt.

## 1. Créer la clé (une seule fois)

Sur un ordinateur avec Java installé (ou Android Studio) :

```
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Choisis un mot de passe solide et note-le. Garde `upload-keystore.jks` en
lieu sûr (gestionnaire de mots de passe, sauvegarde) : sans elle, tu ne
pourras plus publier de mise à jour sans passer par le support Google.

## 2. Ajouter les secrets sur GitHub

Dépôt → Settings → Secrets and variables → Actions → New repository secret :

| Nom | Valeur |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | le fichier encodé : `base64 -w0 upload-keystore.jks` (macOS : `base64 -i upload-keystore.jks`) |
| `ANDROID_KEYSTORE_PASSWORD` | mot de passe du keystore |
| `ANDROID_KEY_ALIAS` | `upload` |
| `ANDROID_KEY_PASSWORD` | mot de passe de la clé (souvent le même) |

## 3. Fabriquer l'AAB

Chaque fusion sur `main` fabrique l'AAB signé (onglet Actions →
« Build » → artefact `imtidad-aab-…`). Sans les secrets, l'AAB est signé
avec une clé de test et sera refusé par le Play Store.

Lors du premier envoi sur la Play Console, active « Play App Signing » :
Google garde la clé finale de l'app, et ta clé d'envoi peut être remplacée
si elle est perdue.
