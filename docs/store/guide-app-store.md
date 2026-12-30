# Imtidad sur iPhone : guide pas à pas

Pas besoin de Mac : l'app est fabriquée, signée et envoyée par GitHub
(workflow **iOS**). Les libellés **en gras** sont ceux des sites (en anglais).

## 1. Compte Apple

1. https://developer.apple.com/account : le compte doit être actif
   (**Apple Developer Program**, abonnement annuel payé).
2. Au même endroit, **Membership details** : noter le **Team ID**
   (10 caractères).
3. https://appstoreconnect.apple.com → **Business** : accepter les contrats
   proposés, s'il y en a. L'app est gratuite : pas besoin d'infos bancaires.

## 2. Identifiant de l'app

https://developer.apple.com/account/resources/identifiers/list → **+** →
**App IDs** → **App** :

- **Description** : Imtidad
- **Bundle ID** : **Explicit**, `com.imtidad.app`
- **Capabilities** : cocher **Sign In with Apple**
- **Continue** → **Register**

## 3. Fiche vide dans App Store Connect

https://appstoreconnect.apple.com/apps → **+** → **New App** :

- **Platforms** : iOS
- **Name** : امتداد - رفيقك مع القرآن
- **Primary Language** : Arabic
- **Bundle ID** : com.imtidad.app
- **SKU** : imtidad
- **User Access** : Full Access

Dans **App Information**, noter l'**Apple ID** (un nombre) : il sert au lien de
l'app (`appStoreId` dans `lib/src/app/share.dart`).

## 4. Clé pour l'envoi automatique

https://appstoreconnect.apple.com/access/integrations/api → **Team Keys** →
**Generate API Key** (la première fois : **Request Access**) :

- **Name** : GitHub
- **Access** : **Admin** (nécessaire pour que GitHub signe sans certificat)

Télécharger le fichier `.p8` (**une seule fois possible**, à garder en lieu
sûr), et noter le **Key ID** et l'**Issuer ID**.

Puis https://github.com/linkina/imtidad/settings/secrets/actions →
**New repository secret**, quatre fois :

| Nom | Valeur |
|---|---|
| `APPLE_TEAM_ID` | Team ID |
| `APPLE_API_KEY_ID` | Key ID |
| `APPLE_API_ISSUER_ID` | Issuer ID |
| `APPLE_API_KEY_P8` | tout le contenu du fichier `.p8` (ouvert avec le Bloc-notes) |

Ne jamais envoyer le fichier `.p8` dans une conversation.

## 5. Firebase (compte, cercles, sauvegarde)

https://console.firebase.google.com/project/imtidad-e7f1e/settings/general →
**Add app** → **iOS** :

- **Apple bundle ID** : com.imtidad.app
- **Register app**, puis télécharger `GoogleService-Info.plist`. Ce fichier
  n'est pas secret : il sert à remplir `imtidadIosFirebaseOptions` et le lien
  de retour Google dans `ios/Runner/Info.plist`.

Puis **Authentication** → **Sign-in method** → **Add new provider** → **Apple**
→ **Enable** → **Save** (les autres champs restent vides pour l'iPhone).

Pour que la suppression du compte annule aussi l'autorisation Apple, Firebase
peut demander une clé **Sign in with Apple** dans cette même page.

## 6. Envoyer une version à TestFlight

https://github.com/linkina/imtidad/actions/workflows/ios.yml →
**Run workflow**. Ensuite, dans App Store Connect → **TestFlight** →
**Internal Testing** → **+** : créer un groupe et s'y ajouter. Installer
l'app **TestFlight** sur l'iPhone et ouvrir l'invitation reçue par e-mail.

Si l'iPhone d'essai utilise un autre compte Apple que celui du compte
développeur, deux possibilités :

- **External Testing** avec un lien public (**Public Link**) : n'importe quel
  iPhone peut l'ouvrir, après un premier examen rapide d'Apple ;
- ou inviter ce compte dans **Users and Access**, puis l'ajouter au groupe de
  test interne.

## 7. À vérifier sur l'iPhone

- heures de prière, adhan court et rappels, téléphone verrouillé ;
- écoute écran éteint, enregistrement, tasmi3 (téléphone et IA) ;
- qibla, partage, connexion Apple et Google, suppression du compte.

## 8. Avant l'envoi à Apple

- textes à copier : [fiche-app-store.md](fiche-app-store.md) ; captures iPhone (ar, fr, en) ;
- **App Privacy** : réponses dans fiche-app-store.md ;
- **Age Rating** : réponses dans fiche-app-store.md ;
- **Digital Services Act** : statut **trader** ou non, demandé pour l'Europe ;
- autorisations des contenus : Apple peut demander une preuve des droits
  (texte et polices du Complexe du Roi Fahd, récitations, tafsirs).
