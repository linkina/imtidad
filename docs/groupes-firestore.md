# Groupes : mettre en ligne les règles Firestore

Les cercles (khatma de groupe) sont enregistrés dans Firestore, projet
`imtidad-e7f1e`. Ils ne fonctionnent qu'une fois les règles de
`firestore.rules` publiées. Sans elles, l'app affiche « L'opération n'a pas
abouti ».

## Étapes (depuis un ordinateur, l'éditeur charge mal sur téléphone)

1. Ouvrir https://console.firebase.google.com et choisir le projet
   **imtidad-e7f1e**.
2. Menu de gauche : **Firestore Database**, puis l'onglet **Règles**
   (Rules).
3. Tout sélectionner dans l'éditeur et le supprimer.
4. Copier tout le contenu du fichier `firestore.rules` du dépôt (bouton
   « Copy raw file » sur GitHub) et le coller.
5. Cliquer sur **Publier** (Publish). La mise en ligne prend environ une
   minute.

## Index

Aucun index composite n'est nécessaire au départ. Si Firebase en demande un
(message avec un lien dans le journal de l'app), cliquer sur le lien suffit.

## Ce qui est enregistré

- `groups/{id}` : nom du cercle, code, créatrice, découpage (juz' ou hizb),
  riwaya, numéro de khatma, liste des membres, classement oui/non.
- `groups/{id}/members/{uid}` : nom choisi par la personne et nombre de parts
  lues.
- `groups/{id}/parts/{khatma}_{part}` : qui a pris la part, lue ou non.
- `codes/{code}` : lien entre le code d'invitation et le cercle.
- `reports/{id}` : signalements (verset, dhikr ou membre d'un cercle), avec la
  raison et les précisions. Seule l'admin (`admins/{uid}`) peut les lire, dans
  Plus → Admin → Signalements.
- `messages/{id}` : messages du formulaire « Nous contacter » (sujet, message,
  e-mail facultatif). Seule l'admin les lit, dans Plus → Admin → Messages.

Les comptes sont anonymes : aucune adresse e-mail ni numéro n'est stocké.

## Vérification

Les règles ont été testées avec l'émulateur Firestore (44 cas : rejoindre
avec le code, prendre une part déjà prise, cocher la part d'une autre
personne, retirer un membre, transmettre puis supprimer un cercle, envoyer et lire les signalements…).
