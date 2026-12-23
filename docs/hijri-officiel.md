# Dates hégiriennes officielles par pays

L'app calcule la date hégirienne (calendrier Umm al-Qura), avec un ajustement manuel de ±1 ou 2 jours dans les réglages. Chaque pays annonce le début du mois après l'observation du croissant. L'admin fixe ces dates officielles dans l'app, sans nouvelle version.

Rien n'est deviné : tant qu'aucune date n'est saisie pour un pays, l'app garde le calendrier calculé.

## Où les saisir

Dans l'app : écran Admin, onglet « Date hégirienne ». On choisit le pays, puis le 1er jour du mois parmi les deux dates possibles (mois en cours de 29 ou 30 jours). La dernière date se retire avec la corbeille, pour la corriger.

Au même endroit dans la console, si besoin : console Firebase, projet `imtidad-e7f1e`, Firestore Database, document `config/hijri` :

| Champ | Type | Valeur |
| --- | --- | --- |
| `format` | number | `1` |
| `countries` | map | une entrée par pays |

Dans `countries`, chaque pays est une map dont le nom est le code à 2 lettres du pays (`MA` pour le Maroc, `SA`, `FR`…). Chaque entrée de cette map :

- nom : le mois hégirien sous la forme `AAAA-MM` (année hégirienne, mois de 01 à 12 ; `09` Ramadan, `10` Shawwal, `12` Dhul-Hijja) ;
- valeur (string) : la date grégorienne du **1er jour** de ce mois, sous la forme `AAAA-MM-JJ`, telle qu'annoncée officiellement (au Maroc, par le Ministère des Habous).

Exemple de forme seulement (dates fictives, à ne pas recopier) :

```
format: 1
countries:
  MA:
    "1400-09": "2000-01-01"
    "1400-10": "2000-01-30"
```

## Comment l'app s'en sert

- Le pays est celui de la ville choisie pour les heures de prière.
- Une date officielle vaut jusqu'au début officiel du mois suivant, 30 jours au plus. Tant que le mois suivant n'est pas fixé, il commence le 31e jour, et la suite garde le calendrier calculé, décalé pour s'enchaîner sans saut.
- L'ajustement manuel de l'utilisateur s'ajoute à la date officielle. Il est gardé à part de celui du calendrier calculé et part de 0, pour ne pas corriger deux fois.
- Avant la première date fixée, ou dans un pays sans date, l'app garde le calendrier calculé avec l'ajustement manuel.
- Les dates sont lues au démarrage et gardées sur le téléphone : elles servent aussi sans internet.
- Elles s'appliquent partout : date de l'en-tête, Siyam (Ramadan, ayyam al-bid), défis (Shawwal, Arafa, Achoura), rappels de jeûne.

## Notification de l'Aïd

Noter le 1er Chawwal ou le 1er Dhou al-Hijja d'un pays déclenche aussi les vœux de l'Aïd sur les téléphones Android de ce pays (`lib/src/events/eid_watch.dart`), sans serveur :

- la notification part au Maghrib de la veille de l'Aïd, ou dès que le téléphone lit la date si elle est notée plus tard, jamais entre minuit et 7 h ;
- app fermée, le téléphone lit `config/hijri` toutes les 15 minutes environ, à partir de 17 h, de 3 jours avant la date calculée jusqu'à ce que la date soit connue. Android peut retarder cette lecture (économie de batterie) ou l'empêcher (arrêt forcé de l'app) ;
- sans date notée, ou sans ville choisie : pas de notification, la fenêtre s'ouvre le jour calculé ;
- chaque lecture compte dans le quota gratuit de Firestore (50 000 par jour pour toute l'app).

## Règles Firestore

`firestore.rules` autorise la lecture de `config/hijri` à l'app (connexion anonyme) et l'écriture seulement à l'admin. Les règles doivent être publiées dans la console pour que l'onglet Admin puisse enregistrer.
