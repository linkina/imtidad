# Pages légales du site

`build_pages.py` fabrique les pages statiques servies par Firebase Hosting :

- `web/privacy/` : politique de confidentialité (fr = index.html, en.html, ar.html) ;
- `web/delete-account/` : suppression du compte (URL demandée par Google Play).

Modifier le texte dans `build_pages.py`, puis :

```sh
python3 tool/legal/build_pages.py
```

Flutter copie `web/` dans `build/web`, et Hosting sert ces fichiers avant la
réécriture vers `index.html`.
