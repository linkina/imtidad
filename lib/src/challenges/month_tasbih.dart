import '../adhkar/adhkar_data.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart' show Riwaya;

/// Fin d'un verset lue dans le mushaf de l'app : les [words] derniers mots
/// du verset [hafs] (numérotation de Hafs) ou [warsh] de la sourate [sura].
class QuranTail {
  const QuranTail(this.sura, this.hafs, this.warsh, this.words);

  final int sura, hafs, warsh, words;

  String? read(QuranText text, Riwaya riwaya) {
    final number = riwaya == Riwaya.warsh ? warsh : hafs;
    final s = text.suras[sura - 1];
    for (final v in s.verses) {
      if (v.number != number) continue;
      final w = v.text.trim().split(RegExp(r'\s+'));
      if (w.length < words) return null;
      return w.skip(w.length - words).join(' ');
    }
    return null;
  }
}

/// Formule du tasbih des mois sacrés : prise dans la base d'adhkar
/// ([adhkarKey]), lue dans le mushaf ([quran]), ou écrite ici avec sa
/// source quand ni l'une ni l'autre ne l'a.
class TasbihFormula {
  const TasbihFormula(
    this.id, {
    this.adhkarKey,
    this.quran,
    this.ar,
    this.sourceAr,
  });

  /// Identifiant stable, clé des comptes enregistrés.
  final String id;

  /// Clé dans la base d'adhkar (texte et source repris de la base).
  final String? adhkarKey;

  /// Formule lue dans le mushaf de l'app.
  final QuranTail? quran;

  /// Texte quand la formule n'est ni dans la base ni dans le mushaf.
  final String? ar;

  /// Source affichée ; sinon celle de la base d'adhkar.
  final String? sourceAr;

  /// Texte à afficher, lu dans la base ou dans le mushaf quand ils l'ont.
  String text(
    AdhkarData data, [
    QuranText? mushaf,
    Riwaya riwaya = Riwaya.hafs,
  ]) =>
      (adhkarKey == null ? null : data.byKey(adhkarKey!)?.ar) ??
      (quran == null || mushaf == null ? null : quran!.read(mushaf, riwaya)) ??
      ar ??
      '';

  /// Source à afficher sous la formule.
  String source(AdhkarData data) =>
      sourceAr ??
      (adhkarKey == null ? null : data.byKey(adhkarKey!)?.sourceAr) ??
      '';
}

/// Formules du tasbih des mois sacrés, une par encadré, dans l'ordre
/// affiché.
///
/// Exception à la règle du README (aucun dhikr tapé dans le dépôt) : les
/// formules sans `adhkarKey` ni `quran` ne sont pas dans la base d'adhkar.
/// Elles ont été choisies par la propriétaire du projet le 14 déc. 2026
/// parmi les sources ci-dessous ; leur texte exact lui est montré avant la
/// fusion.
/// - tahlil : al-Albani, Sahih at-Targhib wa at-Tarhib 1574 (an-Nasa'i,
///   as-Sunan al-Kubra 9916), cité dans https://islamqa.info/ar/220345 ;
/// - abuUmama : al-Albani, Sahih at-Targhib wa at-Tarhib 1575 (Ahmad
///   22198), texte comparé à https://dorar.net/hadith/sharh/92065 ;
/// - baqiyat : Muslim 2137 ; azim : al-Bukhari 6406, Muslim 2694 ;
///   hawqala : al-Bukhari 4205, Muslim 2704 ; tawhid : al-Bukhari 3293,
///   Muslim 2691.
const sacredFormulas = [
  // Muslim 2726, d'après Juwayriya : texte et source de la base d'adhkar.
  TasbihFormula('juwayriya', adhkarKey: 'me:31'),
  TasbihFormula(
    'tahlil',
    ar:
        'سبحان الله وبحمده، ولا إله إلا الله، والله أكبر، عدد خلقه، '
        'ورضا نفسه، وزنة عرشه، ومداد كلماته',
    sourceAr: 'صحيح الترغيب والترهيب للألباني، برقم 1574.',
  ),
  TasbihFormula(
    'abuUmama',
    ar:
        'سبحان الله عدد ما خلق، سبحان الله ملء ما خلق، '
        'سبحان الله عدد ما في الأرض والسماء، '
        'سبحان الله ملء ما في الأرض والسماء، '
        'سبحان الله عدد ما أحصى كتابه، سبحان الله ملء ما أحصى كتابه، '
        'سبحان الله عدد كل شيء، سبحان الله ملء كل شيء، '
        'الحمد لله عدد ما خلق، والحمد لله ملء ما خلق، '
        'والحمد لله عدد ما في الأرض والسماء، '
        'والحمد لله ملء ما في الأرض والسماء، '
        'والحمد لله عدد ما أحصى كتابه، والحمد لله ملء ما أحصى كتابه، '
        'والحمد لله عدد كل شيء، والحمد لله ملء كل شيء',
    sourceAr: 'صحيح الترغيب والترهيب للألباني، برقم 1575.',
  ),
  TasbihFormula(
    'baqiyat',
    ar: 'سبحان الله، والحمد لله، ولا إله إلا الله، والله أكبر',
    sourceAr: 'مسلم، برقم 2137.',
  ),
  TasbihFormula(
    'azim',
    ar: 'سبحان الله وبحمده، سبحان الله العظيم',
    sourceAr: 'البخاري، برقم 6406، ومسلم، برقم 2694.',
  ),
  TasbihFormula(
    'hawqala',
    ar: 'لا حول ولا قوة إلا بالله',
    sourceAr: 'البخاري، برقم 4205، ومسلم، برقم 2704.',
  ),
  // Al-Bukhari 6307 : texte et source de la base d'adhkar.
  TasbihFormula('istighfar', adhkarKey: 'me:33'),
  // Texte de la base ; le mérite de la prière sur le Prophète ﷺ est dans
  // Muslim 408.
  TasbihFormula('salawat', adhkarKey: 'me:29', sourceAr: 'مسلم، برقم 408.'),
  TasbihFormula(
    'tawhid',
    ar:
        'لا إله إلا الله وحده لا شريك له، له الملك وله الحمد، '
        'وهو على كل شيء قدير',
    sourceAr: 'البخاري، برقم 3293، ومسلم، برقم 2691.',
  ),
  // Douaa de Yunus : fin du verset 87 d'Al-Anbiya (86 chez Warsh), lue
  // dans le mushaf ; mérite dans at-Tirmidhi 3505 (jugé authentique par
  // al-Albani).
  TasbihFormula(
    'yunus',
    quran: QuranTail(21, 87, 86, 9),
    sourceAr: 'الأنبياء: 87، والترمذي، برقم 3505.',
  ),
];
