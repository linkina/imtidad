# Icône de l'app

Choix de Sarah (2026-12-12) : « امتداد » en ruqʿa (police Aref Ruqaa, licence
SIL OFL 1.1, assets/fonts/) posé sur un trait doré, avec un point au début, qui se prolonge en trois
points, pour la continuité. Or sur émeraude. Le nom dans la barre du haut
utilise la même police.

Régénérer les icônes Android, web et Play Store (512 px) :

```
node tool/icon/icons.js
```

(Playwright avec Chromium doit être installé.)

Logo or seul de l'écran d'ouverture animé (`assets/images/logo_gold.png`, fond
transparent) et logo de la présentation (`assets/images/logo.png`), même
dessin rendu par Flutter (Playwright n'est pas nécessaire) :

```
flutter test tool/icon/render_splash_test.dart
```
