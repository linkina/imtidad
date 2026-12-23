import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import 'adhkar_data.dart';

/// Texte d'un dhikr à partager : l'arabe tel que l'app l'affiche (versets
/// officiels de la riwaya pour les passages du Coran), puis la source dans
/// la langue de l'app, puis la mention de l'app suivie de son lien (que
/// WhatsApp rend cliquable). Rien n'est retapé.
String dhikrShareText(
  Dhikr d, {
  required QuranText text,
  required Riwaya riwaya,
  required String lang,
  required String footer,
  String? link,
}) {
  final quran = d.quran;
  final arabic = [
    if (d.introAr != null) d.introAr!,
    if (quran != null) ...quran.paragraphs(text, riwaya) else d.ar,
  ];
  final source = lang == 'ar' ? d.sourceAr : d.sourceEn;
  return [
    arabic.join('\n'),
    if (source.isNotEmpty) source,
    link == null ? footer : '$footer\n$link',
  ].join('\n\n');
}
