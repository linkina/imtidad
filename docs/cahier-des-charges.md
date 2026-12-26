# Cahier des charges – Imtidad (امتداد)

Version du 9 décembre 2026. Document de référence de toutes les décisions prises pour l'app.

## Vision et principes

Imtidad (امتداد) est une app native (Flutter), d'abord sur Android, qui aide à garder un lien quotidien avec le Coran : lecture (wird), mémorisation (hifz), adhkar et jeûne. Elle propose les riwayas Hafs et Warsh, et s'adresse à un public international (arabe, français, anglais au lancement).

**Nom :** Imtidad – امتداد, « la continuité ». Titre sur le Play Store : « Imtidad – امتداد : Coran, Hifz & Adhkar ».

**Slogan :** « أحبّ الأعمال إلى الله أدومها وإن قلّ » (hadith rapporté par al-Bukhari et Muslim).

Cinq principes guident toutes les décisions :

- **Fiabilité du texte :** aucun texte coranique ni dhikr n'est tapé ou généré. Tout vient de sources officielles, importé sans modification et vérifié.
- **Hasanat = motivation seulement :** chaque compteur affiche « تقدير تحفيزي فقط، والأجر عند الله ».
- **L'IA aide, elle ne juge pas :** le tasmi3 signale « à revoir », jamais « faux », et ne remplace pas un professeur.
- **Hors ligne d'abord :** Coran, adhkar, progression et tasmi3 fonctionnent sans internet. La voix ne quitte jamais le téléphone.
- **Identité propre :** on reprend des idées d'autres apps (Quranly, Salat First…), jamais leur nom, logo ou design.

## Sources et fiabilité du texte

Le texte de référence vient du Complexe du Roi Fahd pour l'impression du Coran (Médine), qui publie le texte et les polices officielles pour Hafs et Warsh à destination des développeurs.

| Contenu | Source de référence | Contrôle |
| --- | --- | --- |
| Coran Hafs | [Complexe du Roi Fahd](https://qurancomplex.gov.sa/en/) | Comparaison automatique avec Tanzil |
| Coran Warsh | [Complexe du Roi Fahd – Warsh](https://qurancomplex.gov.sa/en/?p=2127) | Comparaison avec le Mushaf Mohammadi |
| Polices | Polices officielles du Complexe, une par riwaya | Vérification visuelle des signes |
| Adhkar | Hisn al-Muslim, avec la référence du hadith sous chaque dhikr | Revue par un savant |

Règles de sécurité :

1. Import direct des fichiers officiels, sans recopie ni retouche à la main.
2. Contrôles automatiques : nombre de versets par sourate et par riwaya, empreinte des fichiers.
3. Les écarts avec le Mushaf Mohammadi sont signalés, puis jugés par un relecteur (certains viennent seulement des conventions d'écriture maghrébines, par exemple les points du ف et du ق).
4. Revue écran par écran par un hafiz, et pour Warsh par un connaisseur de cette riwaya, avant toute publication.
5. Bouton « signaler une erreur » sur les versets, les adhkar et le tasmi3.

## Structure et navigation

Navigation retenue : **Accueil · Wird · Hifz · Adhkar · Siyam** en bas de l'écran, et « Plus » (mon avancement, Coran complet, réglages, signaler une erreur, à propos et sources) depuis une icône en haut de l'accueil. Chacun des onglets Wird, Hifz, Adhkar et Siyam se termine par sa propre section de défis.

| Onglet | Contenu principal | Défis de l'onglet |
| --- | --- | --- |
| Accueil | Prochaine prière, résumé du jour, raccourcis | — |
| الورد (Wird) | Objectif du jour, reprise, lecture libre, saisie manuelle, hasanat | تحديات الورد |
| الحفظ (Hifz) | Plan sabaq/sabqi/manzil, quiz, révision, erreurs, tasmi3, calendrier | تحديات الحفظ |
| الأذكار (Adhkar) | Adhkar du matin et du soir, lecteur avec compteur, tasbih | تحديات الأذكار |
| الصيام (Siyam) | Rappels, suivi, qada, Ramadan | تحديات الصيام |

Le choix de riwaya (حفص / ورش) reste accessible en haut de l'écran, avec la date hégirienne du pays de l'utilisateur.

## Wird (lecture quotidienne)

Le wird est un nombre total de versets par jour, qui augmente progressivement selon la régularité de l'utilisateur.

**Objectif et suivi**

- Objectif du jour en versets, pages ou minutes, avec un anneau de progression.
- Série de jours consécutifs et vue de la semaine, avec une option « mettre la série en pause » pour les imprévus.
- Hasanat = lettres lues × 10, avec la mention « motivation seulement ».

**Hasanat : règle de calcul**

- Basée sur le hadith de Tirmidhi : une lettre = une bonne action, multipliée par dix.
- Lettres arabes seulement : sans harakat, signes d'arrêt, numéros ni espaces.
- Calcul fait une fois par verset et par riwaya, puis stocké.
- À valider avec un savant : le alif suscrit (ٰ) et le décompte des lettres isolées (الم، حم…).

**Reprise et choix du point de départ**

- Le dernier verset lu est mémorisé par riwaya, et le bouton « تابع من حيث توقفت » y ramène.
- Changer de wird : repartir d'une sourate, d'un juz', d'un hizb, d'une page ou d'un verset précis.

**Deux modes de lecture**

| | Continuer mon wird | Lecture libre |
| --- | --- | --- |
| Compte dans les hasanat | Oui | Oui |
| Compte dans le total de versets du wird | Oui | Oui |
| Déplace la position du wird | Oui | Non |

**Saisie manuelle (« أضف قراءة »)**

Pour ce qui a été lu hors de l'app, par exemple sur un mushaf papier :

- Choix de la sourate et des versets de… à…, ou par page ou par juz'. Plusieurs passages possibles dans une même saisie.
- Date : aujourd'hui par défaut, ou jusqu'à 7 jours en arrière.
- Effets : hasanat calculées, versets ajoutés au total et à l'objectif, position du wird déplacée à la fin du passage.
- Alerte si un passage a déjà été compté le même jour.

## Coran complet (المصحف)

Le Coran complet est accessible depuis la page Wird et depuis le menu Plus, et s'ouvre toujours en demandant le mode : continuer mon wird ou lecture libre.

- Navigation par sourate, juz', hizb, page du mushaf ou verset précis (sourate + numéro).
- Recherche d'un mot pour trouver un verset.
- Marque-pages, mode nuit, taille du texte réglable.
- Affichage dans la police officielle de la riwaya choisie, Hafs ou Warsh.
- Récitations audio par sourate, téléchargées seulement à la demande.

## Hifz (mémorisation et révision)

Le Hifz combine un plan quotidien, des quiz, une révision espacée et un tasmi3 vocal hors ligne. Le tajweed n'est pas inclus dans la version 1.

- **Plan sabaq / sabqi / manzil :** chaque jour, nouvelle portion (sabaq), révision récente (sabqi) et révision ancienne (manzil), pour que chaque page revienne avant d'être oubliée. La quantité de chaque portion se règle selon le rythme de l'utilisateur, et l'app affiche le plan du lendemain une fois celui du jour terminé.
- **Quiz du jour :** 15 questions (compléter le verset, verset suivant, de quelle sourate), en commençant par ce qui a le plus besoin de révision.
- **Révision espacée :** chaque verset mémorisé revient au bon moment, plus souvent s'il est mal su.
- **Journal des erreurs :** chaque erreur de quiz ou de tasmi3 revient jusqu'à être corrigée.
- **Calendrier « سجلّ الحفظ » :** chaque jour en couleur (nouvel apprentissage, révision, les deux, rien), avec un résumé du mois.
- **Saisie manuelle :** « j'ai mémorisé / révisé tel passage » avec un professeur ou hors de l'app, pour garder le calendrier et « تقدّمي » complets.
- **Répétition audio :** un verset ou un passage répété N fois.

**Tasmi3 vocal (Tilawa)**

- Moteur open source Tilawa : suivi mot à mot, détection des mots faux, oubliés, ajoutés ou des passages sautés, 100 % hors ligne (licences MIT et CC BY 4.0).
- Affiche « à revoir » et le mot entendu sous le mot attendu. L'utilisateur peut réécouter son audio.
- Mention : « une aide à la pratique, ne remplace pas un professeur ».
- À vérifier avant de s'engager : la prise en charge de Warsh par Tilawa. Si elle manque, tasmi3 en Hafs d'abord, Warsh ensuite.
- Fait (2026-12-13) : tasmi3 IA en Hafs avec recite_quran (licence « لوجه الله », apps gratuites seulement), modèle de 73 Mo téléchargé seulement si l'utilisateur l'active ; Warsh reste sur la reconnaissance vocale du téléphone. Seul notre texte officiel est affiché (correspondance mot à mot, 15:7 en ancien mode).
- Version ultérieure : tajweed, avec par exemple le modèle [HisnLabs Tajweed v2](https://huggingface.co/HisnLabs/tajweed-v2), qui couvre Hafs et Warsh.

## Adhkar

L'onglet Adhkar s'ouvre sur deux cartes, matin et soir, qui mènent chacune à un écran de lecture inspiré de Salat First.

**Écran de lecture**

- En haut : retour, titre (« أذكار الصباح » ou « أذكار المساء »), réglages.
- Au centre : le texte du dhikr, une ligne sur son fadl et sa source (hadith).
- En bas : position (ex. 1/25), compteur rond, flèches précédent/suivant, nombre de répétitions (« مرة واحدة », « 3 مرات »…).
- Passage automatique au dhikr suivant quand l'objectif est atteint. À la fin, la séance est cochée et compte dans la série.

**Tasbih et choix personnels**

- Tasbih avec objectif au choix (33, 99, 100, 313, 1000 ou nombre libre), tours, bouton annuler (-1).
- L'utilisateur compose sa liste d'adhkar à partir de la liste vérifiée, et peut ajouter les siens (marqués « ajouté par moi »).
- Réglages : son au toucher, vibration et intensité, alerte à l'objectif, rappel tous les 33, confirmation avant remise à zéro, écran toujours allumé.
- Historique quotidien des tasbih.

**Règles**

- Source : Hisn al-Muslim, adhkar authentiques seulement, revus par un savant.
- Rappels : matin après le Fajr, soir après le Asr, selon l'heure de prière locale. La fenêtre exacte est à faire confirmer par le relecteur.
- Option : translittération pour les non-arabophones. Pas d'audio pour les adhkar (décision de Sarah, 2026-12-13).

## Siyam (jeûne)

L'onglet Siyam programme les rappels de jeûne surérogatoire choisis par l'utilisateur et garde la trace de chaque jour jeûné.

**Rappels au choix**

- Lundi et jeudi.
- Ayyam al-bid : les 13, 14 et 15 de chaque mois hégirien, selon le calendrier du pays.
- Pour chaque rappel, le moment : la veille au soir (intention, réveil) et/ou avant le Fajr (suhour), calé sur l'heure de prière locale.

**Suivi**

- Calendrier du mois des jours jeûnés, sur le modèle du calendrier du Hifz.
- Stats : jours jeûnés ce mois-ci et depuis le début, série de lundis et jeudis.
- Compteur de jours à rattraper (qada) : il baisse à chaque jour rattrapé.
- Suivi de Ramadan : jours jeûnés pendant le mois.
- Tout remonte dans l'écran « تقدّمي ».

## Défis par onglet

Les défis apparaissent seulement au bon moment (jour de la semaine, date hégirienne) et terminent chaque onglet. La liste ci-dessous est un point de départ, à valider.

| Onglet | Défi | Quand il apparaît |
| --- | --- | --- |
| Wird | Lire sourate Al-Kahf | Le vendredi (fenêtre jeudi soir → vendredi soir à valider) |
| Wird | Sourate Al-Mulk avant de dormir | De 30 min après l'Isha (20 h sans ville) à 2 h du matin |
| Wird | Khatma pendant Ramadan | Ramadan |
| Hifz | Mémoriser 5 nouveaux versets | Chaque semaine |
| Hifz | Réciter 2 pages sans faute | Chaque jour |
| Adhkar | Salawat sur le Prophète ﷺ × 100 avec compteur | Le vendredi |
| Adhkar | Ayat al-Kursi après chaque prière | Chaque jour |
| Adhkar | Dhikr renforcé | 10 premiers jours de Dhul-Hijja |
| Siyam | 6 jours de Shawwal | Mois de Shawwal |
| Siyam | Jeûne de Arafa | 9 Dhul-Hijja |
| Siyam | Jeûne de Achoura | 9-10 Muharram |

## Accueil (tableau de bord)

- Salutation, date grégorienne et hégirienne, ville.
- Prochaine prière avec compte à rebours, et les 5 heures du jour.
- Résumé du jour : wird, hifz, adhkar, jeûne, hasanat du jour.
- Raccourcis : Coran, Adhkar, Tasbih, Tasmi3, Siyam, Groupe.

## Hasanat comme points

- Les hasanat jouent le rôle de « points » : du jour, de la semaine, au total, avec la mention « motivation seulement ».
- Niveaux possibles selon la régularité (jours actifs), plutôt que selon le nombre de hasanat.

## Groupes et khatma collective

- Cercles privés (famille, amies, halaqa) qu'on rejoint avec un code. Rien n'est partagé tant que l'utilisateur ne l'active pas.
- Khatma de groupe : le Coran est réparti entre les membres (par juz' ou par hizb), chacun coche sa partie, avec progression du groupe et rappels.
- Classement facultatif et désactivé par défaut, basé sur la régularité ou la progression de la khatma, pas sur les hasanat.
- Demande un petit serveur en ligne (comptes et synchronisation), par exemple une offre gratuite de type Firebase ou Supabase.

## Mon avancement (تقدّمي)

L'écran « تقدّمي », dans le menu Plus, résume tout le parcours depuis la date de début, avec un filtre de période : depuis le début, 3 ans, 2 ans, 1 an, 3 mois. Les statistiques sont illustrées par des graphiques (barres des 7 derniers jours, courbes mensuelles et annuelles).

| Domaine | Indicateurs |
| --- | --- |
| Général | Date de début, ancienneté (ex. 1 an et 9 mois) |
| Hifz | Versets mémorisés sur le total de la riwaya (6236 en Hafs, 6214 en Warsh), pourcentage, versets restants, grille des 30 juz', rythme moyen par mois, taux d'erreurs en tasmi3 |
| Wird | Khatmas, versets lus, jours de lecture, plus longue série, temps de lecture, total des hasanat (motivation seulement) |
| Adhkar | Jours d'adhkar du matin et du soir, tasbih |
| Siyam | Jours jeûnés, lundis et jeudis, ayyam al-bid, qada restant |
| Défis | Défis terminés, vendredis avec Al-Kahf |

## International : heures, calendrier, langues

L'app s'adapte au pays de l'utilisateur, sans réglage obligatoire.

- **Date, heure, fuseau :** suivent les réglages du téléphone.
- **Heures de prière :** calculées hors ligne (bibliothèque open source type Adhan), avec la méthode officielle du pays choisie automatiquement : Ministère des Habous (Maroc), Umm al-Qura (Arabie saoudite), Diyanet (Turquie), ISNA (Amérique du Nord), Ligue islamique mondiale par défaut. L'utilisateur peut changer de méthode et ajuster chaque prière de quelques minutes.
- **Calendrier hégirien,** en trois niveaux :
    1. Calendrier calculé par défaut, adapté au pays.
    2. Ramadan, Shawwal et Dhul-Hijja mis à jour par pays d'après les annonces officielles, via un petit fichier de réglages en ligne (sans nouvelle version de l'app).
    3. Réglage manuel de ±1 ou 2 jours.
- **Langues :** arabe, français et anglais au lancement, interface en sens droite-à-gauche pour l'arabe.

## Notifications

Toutes les notifications sont programmées sur le téléphone, arrivent sans internet et s'activent une par une dans les réglages.

| Notification | Moment par défaut |
| --- | --- |
| Prières | À chaque prière, activable prière par prière |
| Rappel du wird | Heure choisie par l'utilisateur |
| Adhkar du matin | Après le Fajr |
| Adhkar du soir | Après le Asr |
| Sourate Al-Kahf | Vendredi |
| Sourate Al-Mulk | 30 min après l'Isha (21 h sans ville), ou à l'heure choisie |
| Jeûne lundi/jeudi, ayyam al-bid | Veille au soir et/ou avant le Fajr |
| Révision du hifz | Heure choisie par l'utilisateur |
| Série en danger | Le soir, si l'objectif du jour n'est pas atteint |

Un réglage « calme » limite le nombre de notifications par jour. Un widget d'écran d'accueil affiche la prochaine prière et la progression du wird.

## Design

Proposition en cours : vert émeraude profond (#0B5D4B) et or (#C9A227), or clair (#E9C46A) pour les accents sur fond sombre, fond ivoire (#F7F4EC) et cartes blanches. Le nom « امتداد » s'affiche en or dans l'en-tête.

## Technique, publication et coûts

L'app sort d'abord sur Android seulement. Elle est développée en Flutter, pour que le même code serve à l'iPhone si l'abonnement Apple est pris plus tard. En attendant, une version web simplifiée pourra être proposée aux utilisateurs d'iPhone. Le code vit dans ce dépôt GitHub, et les fichiers à envoyer au Play Store sont fabriqués automatiquement par GitHub Actions.

**Une seule base de code et une seule base de données**

- Le même code Flutter produit l'app Android et la web app (Flutter Web) : une modification du code s'applique aux deux. Le code doit donc rester compatible web dès le départ (pas de dépendance réservée à Android sans solution web équivalente).
- Publication en deux endroits, automatisée par GitHub Actions : Play Store pour Android, Firebase Hosting pour la web app.
- Données utilisateur dans Firebase (Firestore) : avec le même compte Google, la progression est la même sur mobile et sur web. Chaque version garde une copie locale pour le hors ligne, synchronisée dès que possible.
- Limites connues de la web app : notifications moins fiables (surtout sur iPhone), pas de widget, tasmi3 à tester dans le navigateur.

**Briques techniques**

- Flutter (framework gratuit et open source).
- Base de données locale pour la progression, hors ligne.
- Notifications locales programmées.
- Calcul des heures de prière hors ligne.
- Moteur Tilawa pour le tasmi3, embarqué dans l'app.
- Sauvegarde et synchronisation (connexion Google), et serveur léger pour les groupes (Firebase ou Supabase, offre gratuite).

**Coûts**

| Poste | Coût | Détail |
| --- | --- | --- |
| Flutter | Gratuit | Open source |
| Google Play | Déjà payé | Compte existant, créé avant novembre 2023 : pas de période de test obligatoire |
| Apple Developer Program | 99 USD par an | Reporté |
| GitHub (dépôt + fabrication) | Gratuit au départ | 2 000 minutes par mois pour un dépôt privé |

**Publication sur le Play Store**

1. Fabrication automatique du fichier Android signé (AAB).
2. Fiche du store : nom, description en 3 langues, captures, icône, politique de confidentialité.
3. Test interne avec quelques proches, puis publication.

**Confidentialité**

Une politique de confidentialité est requise : le micro sert uniquement au tasmi3, l'audio n'est ni envoyé ni conservé, et aucune donnée personnelle n'est vendue.

## Suggestions retenues

| Suggestion | Version |
| --- | --- |
| Sauvegarde et synchronisation (connexion Google) | V1 |
| Répétition audio pour le hifz | V1 |
| Planificateur de khatma (« finir en 30 jours » → objectif quotidien calculé) | V1 |
| Widget sur l'écran d'accueil | V1 ou V2 |
| Mode famille ou groupe | V2 |
| Mode enfants (petites sourates, récompenses simples) | V2 |
| Tajweed dans le tasmi3 | V2 |
| Tafsirs (المختصر, الميسر) et أسباب النزول | Fait (docs/sources.md) |
| Traductions du Coran | À décider plus tard |

## Points ouverts

- Identité visuelle définitive (proposition émeraude et or en cours).
- Modèle : entièrement gratuite, dons, ou version premium.
- Liste définitive des défis.
- Prise en charge de Warsh par Tilawa.
- Règle de décompte des hasanat (alif suscrit, lettres isolées) à valider avec un savant.
- Fenêtres horaires : Al-Kahf du vendredi, adhkar du matin et du soir.
- Trouver le relecteur (hafiz, connaisseur de Warsh) et le savant pour les adhkar.

## Étapes de développement

1. Créer le projet Flutter et la fabrication automatique (GitHub Actions).
2. Importer et vérifier les textes officiels Hafs et Warsh.
3. Développer la V1 onglet par onglet : Accueil, Wird et Coran complet, puis Hifz, Adhkar, Siyam, Mon avancement, Groupes.
4. Tests avec des proches, revue du texte par le relecteur.
5. Publication sur le Play Store, puis version web simplifiée pour les iPhone.
