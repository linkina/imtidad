# Fabriquer un APK de test (à la demande)

Les pull requests ne lancent plus que l'analyse et les tests. L'APK de test
et l'AAB du Play Store se fabriquent seulement quand on les demande.

1. Sur GitHub, ouvrir le dépôt, onglet **Actions**.
2. À gauche, choisir **Build**.
3. Bouton **Run workflow** (à droite) :
   - **Use workflow from** : `main`, ou la branche d'une PR à tester ;
   - cocher **APK de test** (déjà coché) ; **AAB pour le Play Store** si
     besoin ; **Version web** pour reconstruire le site (publié seulement
     depuis `main`).
4. **Run workflow**. Après 10 à 15 minutes, ouvrir l'exécution : l'APK est
   en bas, dans **Artifacts** (`imtidad-apk-test-<numéro>`).

Sur main, chaque fusion met encore à jour le site web automatiquement.
