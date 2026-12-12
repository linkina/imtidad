# Dates hégiriennes officielles par pays

L'app calcule la date hégirienne (calendrier Umm al-Qura), avec un ajustement manuel de ±1 ou 2 jours dans les réglages. Pour Ramadan, Shawwal et Dhul-Hijja, chaque pays annonce le début du mois après l'observation du croissant. Ces dates officielles sont tenues à la main dans Firestore, sans nouvelle version de l'app.

Rien n'est deviné : tant qu'aucune date n'est saisie pour un pays, l'app garde le calendrier calculé.

## Où les saisir

Console Firebase, projet `imtidad-e7f1e`, Firestore Database, document `config/hijri` :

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
- Une date officielle vaut pour les 30 jours qui suivent le 1er du mois. Dès que le mois suivant est annoncé (par exemple la fin de Ramadan), il faut ajouter aussi son début : c'est lui qui dit si le mois a eu 29 ou 30 jours.
- Pendant ces jours, l'ajustement manuel ne s'applique pas. Le réglage l'indique.
- En dehors, l'app revient au calendrier calculé avec l'ajustement manuel.
- Les dates sont lues au démarrage et gardées sur le téléphone : elles servent aussi sans internet.
- Elles s'appliquent partout : date de l'en-tête, Siyam (Ramadan, ayyam al-bid), défis (Shawwal, Arafa, Achoura), rappels de jeûne.

## Règles Firestore

`firestore.rules` autorise la lecture de `config/hijri` à l'app (connexion anonyme) et interdit toute écriture depuis l'app. La console Firebase n'est pas concernée par ces règles. Les règles doivent être publiées dans la console pour que l'app puisse lire le document.
