# Défis pilotés depuis Firebase

Les défis de l'app (Kahf, Mulk, tasbih des mois sacrés…) s'ouvrent seuls selon leur calendrier. Depuis la console Firebase, on peut en plus, sans nouvelle version de l'app :

- désactiver un défi de l'app, ou le limiter à des dates ;
- créer un nouveau défi tasbih, avec ses formules, ses dates d'apparition et de disparition, et une fenêtre d'annonce.

Tant que le document n'existe pas, tout reste comme prévu dans l'app.

**Le plus simple : l'onglet Défis de l'écran Admin**, dans l'app. Un interrupteur par défi de l'app, un pour la fenêtre des jours blancs (`whiteDays`) et un par défi créé dans la console. Il écrit `enabled` dans ce même document, pour tout le monde. La console reste utile pour les dates (`from`, `to`) et pour créer un défi.

## Où le saisir

Console Firebase, projet `imtidad-e7f1e`, Firestore Database, collection `config`, document `challenges` :

| Champ | Type | Valeur |
| --- | --- | --- |
| `format` | number | `1` |
| `builtin` | map | réglages des défis de l'app (facultatif) |
| `custom` | map | défis créés dans la console (facultatif) |

Les dates sont des string `AAAA-MM-JJ` (date grégorienne). Les deux dates sont incluses : `from` est le premier jour, `to` le dernier.

## Défis de l'app (`builtin`)

La fenêtre d'Al-Kahf du vendredi suit le défi `kahf` : le couper coupe aussi la fenêtre.

Une entrée par défi, dont le nom est l'identifiant du défi :

| Identifiant | Défi |
| --- | --- |
| `kahf` | Sourate Al-Kahf |
| `mulk` | Sourate Al-Mulk |
| `ramadanKhatma` | Khatma de Ramadan |
| `laylatQadr` | Laylat al-Qadr |
| `hifzWeek` | Hifz de la semaine |
| `hifzDay` | Hifz du jour |
| `adhkarWeek` | Adhkar de la semaine |
| `salawat` | Salawat |
| `kursi` | Ayat al-Kursi |
| `dhulHijja` | Dix jours de Dhul-Hijja |
| `sacredTasbih` | Tasbih des mois sacrés |
| `shawwal` | Six jours de Shawwal |
| `arafa` | Arafa |
| `ashura` | Achoura |

Chaque entrée est une map avec, au choix :

- `enabled` (boolean) : `false` cache le défi partout (accueil, page Défis, fenêtre, notification) ;
- `from` et `to` (string) : le défi ne paraît qu'entre ces dates, et seulement si son propre calendrier l'ouvre aussi.

Un défi absent de `builtin` reste comme prévu. Pour le remettre, il suffit d'enlever son entrée ou de mettre `enabled` à `true`.

## Nouveaux défis (`custom`)

Une entrée par défi. Son nom est un identifiant court, sans espace ni accent (lettres, chiffres, `-` ou `_`), par exemple `tasbihHiver`. Chaque entrée est une map :

| Champ | Type | Valeur |
| --- | --- | --- |
| `enabled` | boolean | `false` pour le cacher sans l'effacer (facultatif) |
| `from` | string | premier jour, `AAAA-MM-JJ` |
| `to` | string | dernier jour, `AAAA-MM-JJ` |
| `popup` | boolean | `true` : fenêtre à l'ouverture de l'app et notification, une fois par personne |
| `title` | map | `ar`, `fr`, `en` : nom du défi (au moins `ar`) |
| `body` | map | `ar`, `fr`, `en` : texte de la fenêtre (facultatif) |
| `formulas` | array | une map par dhikr, dans l'ordre d'affichage |

Chaque élément de `formulas` est une map :

- `ar` (string) : le texte du dhikr, tel qu'il sera affiché ;
- `source` (string) : la source affichée sous le texte (facultatif, mais à mettre pour tout texte religieux).

Un défi sans `from`, `to`, `title` ou formule est ignoré. Au plus 20 défis et 30 formules par défi sont lus.

Exemple de forme seulement (textes et dates à remplacer) :

```
format: 1
builtin:
  kursi:
    enabled: false
custom:
  monDefi:
    from: "2000-01-01"
    to: "2000-01-31"
    popup: true
    title:
      ar: "…"
      fr: "…"
    body:
      ar: "…"
    formulas:
      - ar: "…"
        source: "…"
```

## Comment l'app s'en sert

- Le document est lu au démarrage et gardé sur le téléphone : il sert aussi sans internet.
- Un défi de la console ouvert paraît en haut des défis de l'accueil, et dans l'onglet Adhkar de la page Défis jusqu'à son dernier jour.
- Le compteur marche comme le tasbih des mois sacrés : on choisit un dhikr, on compte sans nombre fixe, et le total reste gardé jusqu'à la remise à zéro.
- Avec `popup: true`, la fenêtre paraît une seule fois à l'ouverture de l'app, pendant les dates du défi. La notification arrive à 10 h le premier jour ouvert, si la fenêtre n'a pas encore été vue. La notification est faite par le téléphone de chacun : elle ne part que si l'app a été ouverte depuis la création du défi.
- Changer `from` repart de zéro : les comptes et la fenêtre « déjà vue » sont liés à l'identifiant et à la date de début. Pour corriger une faute de frappe, ne changer que les textes.
- Les textes saisis dans la console sont affichés tels quels : les relire avant d'enregistrer.

## Règles Firestore

`firestore.rules` autorise la lecture de `config/challenges` à l'app (connexion anonyme) et interdit toute écriture depuis l'app. La console Firebase n'est pas concernée par ces règles. Les règles doivent être publiées dans la console pour que l'app puisse lire le document.
