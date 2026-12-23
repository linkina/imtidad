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

- L'app web « Imtidad web » est enregistrée dans Firebase (2026-12-12) : groupes,
  signalements, formulaire et suivi des testeurs marchent aussi sur le site.
  Pour un domaine personnalisé (app.imtidad.com), l'ajouter aussi dans
  Authentication → Settings → Authorized domains.
- Notifications moins fiables, pas de widget, tasmi3 à tester.
- `firebase.json` envoie `Cache-Control: no-cache` : le navigateur vérifie à
  chaque ouverture s'il existe une version plus récente. Sans cela, Firebase
  Hosting laisse le navigateur garder l'ancienne version pendant une heure.
