import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Une riwaya lue depuis le document officiel (Word) du Complexe du Roi Fahd.
///
/// Rien n'est tapé, corrigé ni normalisé : chaque verset est une portion
/// exacte du texte officiel. [KfgqpcDocument.parse] vérifie d'ailleurs que
/// recoller les versets redonne exactement chaque paragraphe du document.
class QuranText {
  QuranText(this.suras);

  final List<Sura> suras;

  int get verseCount => suras.fold(0, (n, s) => n + s.verses.length);

  /// Tous les versets dans l'ordre du mushaf (index global à partir de 0).
  late final List<Verse> allVerses = [for (final s in suras) ...s.verses];

  late final List<int> _suraFirstIndex = () {
    final result = <int>[];
    var i = 0;
    for (final s in suras) {
      result.add(i);
      i += s.verses.length;
    }
    return result;
  }();

  /// Index global du verset [verse] de la sourate [sura].
  int indexOf(int sura, int verse) => _suraFirstIndex[sura - 1] + verse - 1;

  /// Nombre de pages du mushaf.
  int get pageCount => allVerses.last.page;

  /// Index global du premier verset qui commence sur chaque page.
  late final List<int> _pageFirstIndex = () {
    final result = List<int>.filled(pageCount + 2, -1);
    for (var i = allVerses.length - 1; i >= 0; i--) {
      result[allVerses[i].page] = i;
    }
    result[pageCount + 1] = allVerses.length;
    // Une page sans début de verset reprend l'index de la suivante.
    for (var p = pageCount; p >= 1; p--) {
      if (result[p] < 0) result[p] = result[p + 1];
    }
    return result;
  }();

  /// Versets qui commencent sur la page [page] (1 à [pageCount]).
  List<Verse> versesOnPage(int page) =>
      allVerses.sublist(_pageFirstIndex[page], _pageFirstIndex[page + 1]);

  /// Index global du premier verset de la page [page].
  int firstIndexOnPage(int page) => _pageFirstIndex[page];
}

class Sura {
  Sura({required this.number, required this.headers, required this.verses});

  /// Numéro de sourate (1 à 114), déduit de l'ordre dans le document.
  final int number;

  /// Paragraphes non numérotés qui précèdent le premier verset, tels quels :
  /// le titre de la sourate, puis la basmala quand elle est écrite à part.
  final List<String> headers;

  final List<Verse> verses;
}

class Verse {
  Verse({
    required this.sura,
    required this.number,
    required this.text,
    required this.endMarker,
    required this.page,
  });

  final int sura;

  /// Numéro lu dans le marqueur de fin de verset du document (۝ + chiffres).
  final int number;

  /// Texte exact du verset, sans le marqueur de fin.
  final String text;

  /// Marqueur de fin de verset tel qu'il figure dans le document
  /// (espace insécable, ۝ et numéro), à afficher après [text].
  final String endMarker;

  /// Page du mushaf où commence le verset (sauts de page du document).
  final int page;
}

class KfgqpcFormatException implements Exception {
  KfgqpcFormatException(this.message);
  final String message;
  @override
  String toString() => 'KfgqpcFormatException: $message';
}

/// Lecture du document Word officiel, sans aucune modification du texte.
abstract final class KfgqpcDocument {
  /// Fin de verset dans le document : espace insécable, U+06DD, chiffres
  /// arabo-indiens.
  static final _verseEnd = RegExp(' ۝([٠-٩]+)');

  static final _token = RegExp(
    r'<w:p[ >]|</w:p>|<w:br w:type="page"/>|<w:t(?: [^>]*)?>([^<]*)</w:t>',
  );

  /// Extrait `word/document.xml` d'un fichier .docx.
  static String documentXml(Uint8List docxBytes) {
    final archive = ZipDecoder().decodeBytes(docxBytes);
    final file = archive.findFile('word/document.xml');
    if (file == null) {
      throw KfgqpcFormatException('word/document.xml absent du document');
    }
    return utf8.decode(file.content);
  }

  static QuranText parse(Uint8List docxBytes) =>
      parseDocumentXml(documentXml(docxBytes));

  static QuranText parseDocumentXml(String xml) {
    final paragraphs = _paragraphs(xml);
    final suras = <Sura>[];
    var pendingHeaders = <String>[];
    List<Verse>? current;

    for (final p in paragraphs) {
      final text = p.text;
      if (!text.contains('۝')) {
        pendingHeaders.add(text);
        continue;
      }
      var pos = 0;
      final rebuilt = StringBuffer();
      for (final m in _verseEnd.allMatches(text)) {
        var verseText = text.substring(pos, m.start);
        // Les versets d'un même paragraphe sont séparés par une espace.
        if (pos > 0) {
          if (!verseText.startsWith(' ')) {
            throw KfgqpcFormatException('séparateur inattendu entre versets');
          }
          verseText = verseText.substring(1);
          rebuilt.write(' ');
        }
        final number = _arabicIndicToInt(m.group(1)!);
        if (number == 1) {
          current = <Verse>[];
          suras.add(
            Sura(
              number: suras.length + 1,
              headers: List.unmodifiable(pendingHeaders),
              verses: current,
            ),
          );
          pendingHeaders = <String>[];
        }
        if (current == null || number != current.length + 1) {
          throw KfgqpcFormatException(
            'numérotation inattendue : verset $number après '
            '${current?.length ?? 0} (sourate ${suras.length})',
          );
        }
        if (pendingHeaders.isNotEmpty) {
          throw KfgqpcFormatException(
            'paragraphe non numéroté au milieu '
            'de la sourate ${suras.length}',
          );
        }
        current.add(
          Verse(
            sura: suras.length,
            number: number,
            text: verseText,
            endMarker: m.group(0)!,
            page: p.pageAt(pos == 0 ? 0 : pos + 1),
          ),
        );
        rebuilt
          ..write(verseText)
          ..write(m.group(0));
        pos = m.end;
      }
      rebuilt.write(text.substring(pos));
      if (text.substring(pos).trim().isNotEmpty) {
        throw KfgqpcFormatException('texte après le dernier verset');
      }
      // Preuve qu'aucun caractère n'a été perdu ni ajouté.
      if (rebuilt.toString() != text) {
        throw KfgqpcFormatException('le découpage ne redonne pas le texte');
      }
    }
    if (pendingHeaders.isNotEmpty) {
      throw KfgqpcFormatException('paragraphes non numérotés en fin de texte');
    }
    return QuranText(List.unmodifiable(suras));
  }

  static List<_Paragraph> _paragraphs(String xml) {
    final result = <_Paragraph>[];
    var page = 1;
    StringBuffer? buf;
    List<(int, int)>? pageMarks;
    for (final m in _token.allMatches(xml)) {
      final tok = m.group(0)!;
      if (tok.startsWith('<w:t')) {
        buf?.write(_decodeXmlText(m.group(1)!));
      } else if (tok.startsWith('<w:br')) {
        page++;
        pageMarks?.add((buf!.length, page));
      } else if (tok == '</w:p>') {
        if (buf != null && buf.isNotEmpty) {
          result.add(_Paragraph(buf.toString(), pageMarks!));
        }
        buf = null;
      } else {
        buf = StringBuffer();
        pageMarks = [(0, page)];
      }
    }
    return result;
  }

  static String _decodeXmlText(String s) {
    if (!s.contains('&')) return s;
    return s.replaceAllMapped(RegExp(r'&(amp|lt|gt|quot|apos);|&'), (m) {
      switch (m.group(1)) {
        case 'amp':
          return '&';
        case 'lt':
          return '<';
        case 'gt':
          return '>';
        case 'quot':
          return '"';
        case 'apos':
          return "'";
      }
      throw KfgqpcFormatException('entité XML inattendue');
    });
  }

  static int _arabicIndicToInt(String digits) {
    var n = 0;
    for (final c in digits.codeUnits) {
      n = n * 10 + (c - 0x0660);
    }
    return n;
  }
}

class _Paragraph {
  _Paragraph(this.text, this.pageMarks);

  final String text;

  /// (position dans le texte, page) à chaque saut de page.
  final List<(int, int)> pageMarks;

  int pageAt(int offset) {
    var page = pageMarks.first.$2;
    for (final (pos, p) in pageMarks) {
      if (pos <= offset) page = p;
    }
    return page;
  }
}
