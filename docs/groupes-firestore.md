# Groupes : mettre en ligne les règles Firestore

Les cercles coraniques (khatma ensemble) sont enregistrés dans Firestore, projet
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

- `groups/{id}` : nom du cercle, code, créatrice, riwaya, type
  `together`, rythme (`paceUnit` juz/hizb/page et `perDay`), nombre
  d'unités (`total`), premier jour de la khatma en cours (`startDay`,
  AAAA-MM-JJ), numéro de la khatma (`round`), liste des membres.
- `groups/{id}/members/{uid}` : nom choisi par la personne, jours lus de la
  khatma en cours (`readRound`, `readDays`) et nombre total de portions
  lues.
- `groups/{id}/parts/…` : parts des anciens cercles (parts réparties). Plus
  écrites ; effacées avec le cercle. Un ancien cercle est converti en khatma
  ensemble quand sa créatrice l'ouvre (1 hizb par jour s'il était partagé
  en hizb, sinon 1 juz' par jour, à partir de ce jour-là).
- `groups/{id}/quizScores/{période}_{uid}` : résultat du quiz أسئلة القرآن
  (nom, période, semaine, mois, note, bonnes réponses). Créé à 0 quand la
  partie commence, complété à la fin. Une partie quittée reprend où elle s'était
  arrêtée (avancement gardé sur le téléphone) ; un quiz fini peut être
  rejoué, la note ne peut alors que monter.
  Le cercle porte aussi `quizRhythm` (daily/weekly), `quizLevel`,
  `quizSource` (quran = questions automatiques, bank = banque, circle =
  questions du cercle), `quizTheme` (un thème ou all) et `quizLang`.
- `groups/{id}/quizSets/{période}_{source}…` : questions tirées pour la
  période, fixées par le premier membre qui joue (tout le cercle a les mêmes
  questions) ; plus modifiables ensuite.
- `groups/{id}/circleQuestions/{id}` : questions écrites par la créatrice
  (question, 2 à 4 réponses, bonne réponse, source facultative). Visibles
  seulement par les membres, avec la mention « non relue par Imtidad ».
- `quizQuestions/{id}` : banque de questions (thème, niveau, langue, source
  obligatoire, `status` draft/validated, autrice). Écrite par l'admin et les
  testeurs (Plus → Banque de questions) ; une question de testeur reste en
  brouillon jusqu'à ce que l'admin la valide. Seules les questions validées
  sont lisibles par tous et jouées dans les cercles. Un joueur qui signale
  une question met `reported` à true : elle sort du jeu jusqu'à ce que
  l'admin l'enregistre de nouveau.
- Hifz du cercle : `hifzSura` sur le cercle (choisie par la créatrice) et
  `hifzDone` (sourates validées par le tasmi3 suivi en direct, 95 % de mots
  sans faute) sur la fiche de chaque membre.
- Programme de hifz du cercle : `hifzFrom`, `hifzTo`, `hifzPerDay` (1 à 20
  versets par jour) et `hifzStart` sur le cercle ; `hifzRound` augmente de 1
  à chaque nouveau programme. Chaque membre coche « Je l'ai appris » :
  `hifzRound` et `hifzDays` (jours du programme appris) sur sa fiche. Les
  jours d'un ancien programme ne comptent plus. Une portion cochée compte
  aussi dans le Hifz personnel (base locale). Le tasmi3 final (`hifzDone`)
  reste la validation de l'objectif.
- Verset de la semaine : `weekSura`, `weekAyah`, `weekDay` sur le cercle ;
  le texte affiché vient toujours du fichier officiel de la riwaya du cercle.
- Récap de la semaine et insignes : calculés dans l'app à partir des jours
  lus, des résultats du quiz et des khatmas finies (rien de plus en base).
- `codes/{code}` : lien entre le code d'invitation et le cercle.
- `reports/{id}` : signalements (verset, dhikr ou membre d'un cercle), avec la
  raison et les précisions. Seule l'admin (`admins/{uid}`) peut les lire, dans
  Plus → Admin → Signalements.
- `messages/{id}` : messages du formulaire « Nous contacter » (sujet, message,
  e-mail facultatif). Seule l'admin les lit, dans Plus → Messages reçus (son téléphone vérifie toutes les 15 min environ et la prévient par une notification). Elle peut répondre dans l'app (`reply`, `repliedAt`) : l'auteur relit ses messages et la réponse dans « Nous contacter → Mes messages », avec une notification. Champ `name` facultatif (nom du compte Google, seulement si l'auteur coche « Joindre mon nom et mon e-mail »).

Les comptes sont anonymes : aucune adresse e-mail ni numéro n'est stocké.

## Vérification

Les règles ont été testées avec l'émulateur Firestore (139 cas dans
`tool/firestore_rules_test` : rejoindre avec le code, cocher ses jours et
pas ceux des autres, khatma suivante réservée à la créatrice, conversion
des anciens cercles, retirer un membre, transmettre puis supprimer un
cercle, quiz et banque de questions, signalements…).
