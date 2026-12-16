# Test des règles Firestore

```sh
cd tool/firestore_rules_test
npm i firebase-tools@14 @firebase/rules-unit-testing firebase
npx firebase emulators:exec --only firestore --project demo-imtidad "node test.mjs"
```

Demande Java. Résultat attendu : `139 OK, 0 échecs`.
