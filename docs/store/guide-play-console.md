# Publier Imtidad sur Google Play : guide pas à pas

Les libellés **en gras** sont ceux de la Play Console (en anglais). Le compte
développeur est ancien : le test fermé avec 12 testeurs n'est **pas** obligatoire,
on peut publier directement en production (un test interne reste conseillé).

Textes de la fiche : [fiche-play.md](fiche-play.md). Images : `docs/store/`.

---

## 0. Avant de commencer

1. Republier les règles Firestore **à jour** (Firebase Console → **Firestore
   Database** → **Rules** → coller tout `firestore.rules` de `main` →
   **Publish**). Indispensable après la refonte des cercles (khatma ensemble,
   quiz, banque de questions, hifz du cercle) : sans elles, les cercles
   affichent « L'opération n'a pas abouti ».
2. Vérifier que le site est en ligne (déployé par la CI après la fusion) :
   - https://imtidad-e7f1e.web.app/privacy/
   - https://imtidad-e7f1e.web.app/delete-account/

   (mises à jour le 16/12 : cercles, quiz, banque de questions, audio Warsh
   d'EveryAyah)
3. Avoir l'AAB signé avec la clé de publication (voir le fil sur la clé de signature
   et `docs/signature-android.md`).
4. Warsh audio : **inclus** dans la version publiée (Ibrahim Al-Dosary et Yassin
   Al-Jazairi, fichiers d'EveryAyah, crédit affiché dans l'app). Décision de Sarah
   du 12/12, sans attendre la réponse du Complexe Roi Fahd.
5. Récitateurs MP3Quran.net (Hafs et Warsh, sourates entières + minutages des
   versets) : inclus, source citée dans l'app. Décision de Sarah du 19/12 (app
   gratuite, sans pub ni vente).

## 1. Créer l'application

**Home** → **Create app** :

| Champ | Réponse |
|---|---|
| **App name** | امتداد - رفيقك مع القرآن |
| **Default language** | Arabic – ar |
| **App or game** | App |
| **Free or paid** | Free |
| **Declarations** | cocher **Developer Program Policies** et **US export laws** |

→ **Create app**.

## 2. Fiche du Store

**Grow users** → **Store presence** → **Main store listing** : coller les textes
arabes de `fiche-play.md` (langue par défaut), puis :

- **App icon** : `docs/store/icone-512.png`
- **Feature graphic** : `docs/store/image-presentation-ar.png`
- **Phone screenshots** : les 6 images de `docs/store/captures/ar/` dans l'ordre
  (1-accueil … 6-siyam)
- **Save**.

Puis **Manage translations** → **Add your own translations** → cocher
**French – fr-FR** et **English (United States) – en-US** → pour chaque langue :
textes de `fiche-play.md`, image `image-presentation-fr.png` / `-en.png`,
captures `captures/fr/` / `captures/en/` → **Save**.

**Store settings** (même menu) :

| Champ | Réponse |
|---|---|
| **App category** | Books & Reference |
| **Tags** | choisir 2 à 5 tags proches (Religion, Books & reference…) |
| **Email address** | admin@preprodlab.com |
| **Website** | https://imtidad-e7f1e.web.app |
| **Phone number** | laisser vide |

## 3. App content (Policy → App content)

Chaque carte se remplit avec **Start** puis **Save**.

### Privacy policy
`https://imtidad-e7f1e.web.app/privacy/`

### App access
**All functionality is available without special access**.
(La connexion est facultative ; l'onglet Admin est réservé à la gestion interne.)

### Ads
**No, my app does not contain ads**.

### Content rating
**Start questionnaire** :
- **Email address** : admin@preprodlab.com
- **Category** : **All Other App Types** (si proposé : *Reference, News, or Educational*)
- Violence, sexualité, langage, substances, jeux d'argent, peur : **No** partout.
- **Does the app allow users to interact or exchange content?** → **Yes**.
  Les cercles sont privés (on n'y entre qu'avec le code d'invitation) mais les
  membres voient le nom choisi des autres, leurs jours lus, le classement du quiz,
  et les **questions de quiz écrites par la créatrice du cercle** (texte libre).
  Il n'y a ni messagerie, ni photos, ni audio partagés.
  Si des questions de détail suivent (selon la version du questionnaire) :
  - **Users can interact** / **Users can share content** : **Yes** (texte, entre
    membres d'un même cercle invités par code) ;
  - **Unrestricted internet / chat** : **No** ;
  - moyens de modération à citer si demandé : signalement d'un membre et d'une
    question (bouton « Signaler », lus par l'admin), la créatrice peut retirer un
    membre, les questions de testeurs restent en brouillon jusqu'à validation par
    l'admin, une question signalée sort du jeu.
- **Does the app share the user's current physical location with other users?** → **No**
- **Does the app allow users to purchase digital goods?** → **No**
- **Is the app a web browser or search engine?** → **No**

Résultat attendu : **Everyone / PEGI 3** (ou équivalent), avec la mention
**Users Interact**. **Submit**.

### Target audience and content
- **Target age** : cocher **13–15**, **16–17** et **18 and over** (pas les moins
  de 13 ans : sinon les règles « Familles » s'appliquent).
- **Could your store listing unintentionally appeal to children?** → **No**.

### News apps
**No**.

### Data safety
Voir la section 4 ci-dessous.

### Government apps
**No**.

### Financial features
**My app doesn't provide any financial features**.

### Health apps
**My app does not have any health features** (le suivi du jeûne est religieux,
pas médical).

### Advertising ID
**No** (l'app n'utilise pas l'identifiant publicitaire).

### Foreground service permissions
L'app déclare `FOREGROUND_SERVICE_MEDIA_PLAYBACK` pour continuer la récitation
écran éteint. Si la carte apparaît :
- cocher **Media playback** ;
- description : « La récitation du Coran choisie par l'utilisateur continue quand
  l'écran est éteint ou l'app en arrière-plan, avec une notification de lecture. » ;
- **Video link** : une courte vidéo (YouTube non répertoriée) qui montre : lancer
  l'écoute d'une sourate, éteindre l'écran, la notification de lecture.

### Exact alarms
L'app utilise `SCHEDULE_EXACT_ALARM` (autorisation donnée par l'utilisateur) pour
les rappels de prière : aucune déclaration n'est demandée pour cette autorisation.

## 4. Data safety (Sécurité des données)

**Policy** → **App content** → **Data safety** → **Start**.

### Data collection and security
| Question | Réponse |
|---|---|
| **Does your app collect or share any of the required user data types?** | **Yes** |
| **Is all of the user data collected by your app encrypted in transit?** | **Yes** |
| **Which of the following methods of account creation does your app support?** | **OAuth** (Google) — le compte invité anonyme ne demande rien à la personne |
| **Delete account URL** | `https://imtidad-e7f1e.web.app/delete-account/` |
| **Do you provide a way for users to request that some or all of their data is deleted, without requiring them to delete their account?** | **Yes** (par e-mail ; et dans l'app : quitter un cercle, la créatrice supprime ses questions) |

### Data types
Cocher **uniquement** ceux-ci :

| Catégorie → type | Collected | Shared | Processed ephemerally | Required or optional | Purposes |
|---|---|---|---|---|---|
| **Personal info → Name** | Yes | No | No | **Users can choose** | **App functionality**, **Account management** |
| **Personal info → Email address** | Yes | No | No | **Users can choose** | **Account management**, **Developer communications** |
| **Personal info → User IDs** | Yes | No | No | **Required** | **App functionality**, **Account management**, **Fraud prevention, security, and compliance** |
| **App activity → App interactions** | Yes | No | No | **Users can choose** | **Analytics** |
| **Device or other IDs → Device or other IDs** | Yes | No | No | **Users can choose** | **Analytics** |
| **App activity → Other user-generated content** | Yes | No | No | **Users can choose** | **App functionality**, **Developer communications** |
| **App activity → Other actions** | Yes | No | No | **Users can choose** | **App functionality** |

Ce qui correspond à quoi :
- **App interactions**, **Device or other IDs** : statistiques d'utilisation
  (Google Analytics), seulement après un « oui » dans l'app. À déclarer avant
  d'envoyer la première version qui les contient.
- **Name** : nom affiché dans les cercles et le classement du quiz, nom du compte
  Google relié, prénom des testeurs sur les questions de la banque.
- **Email address** : compte Google relié, adresse laissée dans « Nous contacter ».
- **User IDs** : identifiant Firebase (créé au premier lancement), identifiant Google.
- **Other user-generated content** : questions de quiz écrites par la créatrice
  d'un cercle ou par les testeurs (banque de questions), signalements et messages
  « Nous contacter ».
- **Other actions** : jours lus dans la khatma ensemble, résultats du quiz
  (note, classement), sourates de hifz validées dans le cercle.

**Ne pas cocher** :
- **Location** : la position sert au calcul sur le téléphone et n'est jamais envoyée
  (Google ne compte pas le traitement sur l'appareil comme une collecte).
- **Audio** : l'enregistrement du tasmi3 reste sur le téléphone ; la reconnaissance
  vocale est faite par le service du téléphone, pas par Imtidad.
- **App info and performance**, **Device or other IDs**, **Financial info**,
  **Health and fitness**, **Messages**, **Photos and videos**, **Contacts**,
  **Calendar**, **Web browsing** : rien de collecté.

**Shared** = **No** partout : Firebase (Google) agit comme prestataire pour
Imtidad, ce que Google ne compte pas comme un partage. Ce que voient les autres
membres d'un cercle (nom, jours lus, notes, questions) est montré à la demande de
la personne qui rejoint le cercle : Google ne le compte pas non plus comme un
partage avec un tiers.

Vérifier l'aperçu → **Submit**.

## 5. Envoyer la version

Le compte étant ancien, on peut aller directement en production. Conseillé :
d'abord **Testing** → **Internal testing** (jusqu'à 100 testeurs, en ligne en
quelques minutes) pour vérifier l'AAB signé sur ton téléphone.

1. **Release** → **Production** (ou **Testing → Internal testing**) →
   **Create new release**.
2. **App integrity** : accepter **Play App Signing** (Google garde la clé
   d'application ; ta clé sert de clé d'importation).
3. **App bundles** → **Upload** : l'AAB signé (`app-release.aab`).
4. **Release name** : laisser la valeur proposée (ex. `1 (0.1.0)`).
5. **Release notes** (une par langue) :
   ```
   <fr-FR>
   Première version d'Imtidad : Coran (Hafs, Warsh), wird, hifz, adhkar, prière, siyam et cercles.
   </fr-FR>
   <ar>
   الإصدار الأول من امتداد: القرآن (حفص وورش)، الورد، الحفظ، الأذكار، الصلاة، الصيام والحلقات.
   </ar>
   <en-US>
   First release of Imtidad: Quran (Hafs, Warsh), wird, hifz, adhkar, prayer, fasting and circles.
   </en-US>
   ```
6. **Next** → corriger les éventuels avertissements → **Save** →
   **Send changes for review** (onglet **Publishing overview**).
7. **Production** → **Countries / regions** → **Add countries / regions** →
   tous les pays (ou une liste) → **Save**.

L'examen de Google prend en général de quelques heures à quelques jours pour une
nouvelle app.

## 6. Connexion Google après Play App Signing

Google re-signe l'app avec sa propre clé : la connexion Google échoue tant que
son empreinte n'est pas dans Firebase.

1. Play Console → **Test and release** → **App integrity** → **App signing** →
   copier **SHA-1 certificate fingerprint** et **SHA-256** de la section
   **App signing key certificate** (et aussi ceux de l'**Upload key certificate**).
2. Firebase Console → ⚙ **Project settings** → **Your apps** → l'app Android
   `com.imtidad.app` → **Add fingerprint** → coller chaque empreinte → **Save**.
3. Rien à changer dans l'app : Firebase crée le client Android correspondant.
   Tester la connexion Google avec l'app installée depuis Play.
