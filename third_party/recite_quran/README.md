# recite_quran (copie modifiée pour Imtidad)

Origine : paquet [recite_quran 1.0.3](https://pub.dev/packages/recite_quran)
(<https://github.com/Iam-Muslim/ReciteQuran>), licence « لوجه الله تعالى »
(voir `LICENSE`, conditions reprises sans changement : usage seulement dans des
applications entièrement gratuites, sans publicité, abonnement ni achat).

Modifications faites pour Imtidad :

- `ordered_quran_phonemes.json`, `ph_index.npy` et `ref_norm_ph.txt` ne sont plus
  dans le paquet : les données phonétiques sont téléchargées avec le modèle,
  seulement si l'utilisateur active le tasmi3 IA (`QuranMetadataService(loader:)`).
- Recherche de verset à la voix (`tracking/ayah_search/`) retirée (non utilisée).
- Moteur et micro web remplacés par des versions vides : le tasmi3 IA est
  réservé à Android.
- Le modèle `zipformer_p_arabic_v3.int8.onnx` n'est pas dans le paquet : l'app
  le télécharge dans le dossier de support de l'application, là où
  `SherpaEngine` le cherche (`v2_zipformer_<nom>`).

Modèle : Zipformer Quran Streaming Model (Quran-Lab, « Brother Mustafa »).
