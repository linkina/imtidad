# Version web (Firebase Hosting)

Le même code Flutter produit l'app Android et la web app. À chaque pull
request, GitHub Actions fabrique la version web (artefact `imtidad-web-…`).
Après une fusion sur `main`, elle est publiée sur Firebase Hosting,
à l'adresse https://imtidad-e7f1e.web.app, dès que le secret ci-dessous existe.

## Autoriser GitHub à publier (une seule fois, depuis un ordinateur)

1. Console Firebase → projet Imtidad → **Hosting** → « Get started »
   (suivre l'assistant jusqu'au bout, sans rien installer).
2. Roue dentée → **Project settings** → onglet **Service accounts** →
   **Generate new private key** → un fichier JSON est téléchargé.
3. GitHub → dépôt `imtidad` → **Settings** → **Secrets and variables** →
   **Actions** → **New repository secret** :
   - Nom : `FIREBASE_SERVICE_ACCOUNT`
   - Valeur : tout le contenu du fichier JSON.
4. Supprimer ensuite le fichier JSON de l'ordinateur : c'est une clé d'accès.

## Limites connues (cahier des charges)

- Le suivi des vérifications reste local dans le navigateur tant qu'aucune
  app web n'est enregistrée dans Firebase.
- Notifications moins fiables, pas de widget, tasmi3 à tester.
