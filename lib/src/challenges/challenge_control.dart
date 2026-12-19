import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../firebase/firebase_boot.dart';
import 'month_tasbih.dart';

/// Pilotage des défis depuis la console Firebase, sans nouvelle version de
/// l'app : document Firestore `config/challenges` (voir
/// docs/defis-firebase.md).
///
/// ```
/// format: 1
/// builtin:                       // défis de l'app, par identifiant
///   kahf: { enabled: false }
///   sacredTasbih: { from: "AAAA-MM-JJ", to: "AAAA-MM-JJ" }
/// custom:                        // défis tasbih créés dans la console
///   monDefi:
///     enabled: true
///     from: "AAAA-MM-JJ"
///     to: "AAAA-MM-JJ"
///     popup: true
///     title: { ar: "…", fr: "…", en: "…" }
///     body: { ar: "…", fr: "…", en: "…" }
///     formulas: [ { ar: "…", source: "…" }, … ]
/// ```
///
/// Les dates sont des jours entiers, inclus. Sans document (ou hors ligne
/// sans copie gardée), les défis de l'app restent comme prévu.
class ChallengeControl extends ChangeNotifier {
  ChallengeControl();

  static const cacheKey = 'challenges.control';
  static const format = 1;

  /// Limites de lecture, pour qu'une erreur de saisie ne bloque pas l'app.
  static const maxCustom = 20;
  static const maxFormulas = 30;
  static const maxText = 1500;

  ChallengeSettings _data = const ChallengeSettings();

  ChallengeSettings get data => _data;

  /// Le défi de l'app [id] (nom de [ChallengeId]) peut-il paraître le jour
  /// de [now] ? Il faut encore que son propre calendrier l'ouvre.
  bool allows(String id, DateTime now) {
    final b = _data.builtin[id];
    if (b == null) return true;
    return b.enabled && _inRange(now, b.from, b.to);
  }

  /// Défis de la console ouverts le jour de [now].
  List<CustomChallenge> openCustom(DateTime now) => [
    for (final c in _data.custom)
      if (c.isOpen(now)) c,
  ];

  CustomChallenge? customById(String id) =>
      _data.custom.where((c) => c.id == id).firstOrNull;

  /// Remplace les réglages par ceux de [data] (contenu du document). Renvoie
  /// false si le format est inconnu.
  bool apply(Map<String, Object?> data) {
    final parsed = parse(data);
    if (parsed == null) return false;
    _data = parsed;
    notifyListeners();
    return true;
  }

  /// Charge les réglages gardés sur le téléphone (sans réseau).
  void loadCache(SharedPreferences prefs) {
    final raw = prefs.getString(cacheKey);
    if (raw == null) return;
    try {
      final data = jsonDecode(raw);
      if (data is Map<String, Object?>) apply(data);
    } catch (_) {
      // Copie illisible : défis de l'app comme prévu.
    }
  }

  /// Lit le document en ligne, l'applique et le garde sur le téléphone.
  /// Renvoie true si quelque chose a changé.
  Future<bool> refresh(
    SharedPreferences prefs,
    Future<Map<String, Object?>?> Function() fetch,
  ) async {
    final data = await fetch();
    if (data == null) return false;
    final parsed = parse(data);
    if (parsed == null) return false;
    final encoded = jsonEncode(parsed.toJson());
    if (encoded == prefs.getString(cacheKey)) return false;
    await prefs.setString(cacheKey, encoded);
    _data = parsed;
    notifyListeners();
    return true;
  }

  /// Lecture du document lui-même, ou null (pas de réseau, pas de document…).
  static Future<Map<String, Object?>?> fetchFirestore() async {
    if (!await FirebaseBoot.ensure()) return null;
    try {
      final snap = await FirebaseFirestore.instance
          .doc('config/challenges')
          .get()
          .timeout(const Duration(seconds: 10));
      return snap.data();
    } catch (e) {
      debugPrint('Réglages des défis indisponibles : $e');
      return null;
    }
  }

  /// Identifiant de la fenêtre des jours blancs dans `builtin` (elle n'est
  /// pas un défi, mais se pilote de la même façon).
  static const whiteDaysId = 'whiteDays';

  /// Active ou désactive pour tout le monde le défi de l'app [id] (ou
  /// [whiteDaysId]) ; [custom] : un défi créé dans la console. Réservé à
  /// l'admin (règles Firestore). Met aussi à jour la copie du téléphone.
  static Future<void> setEnabled(
    String id,
    bool enabled, {
    bool custom = false,
  }) async {
    if (!await FirebaseBoot.ensure()) {
      throw StateError('Firebase indisponible');
    }
    await FirebaseFirestore.instance.doc('config/challenges').set({
      'format': format,
      custom ? 'custom' : 'builtin': {
        id: {'enabled': enabled},
      },
    }, SetOptions(merge: true));
    await refreshChallengeControl();
  }

  static final _dateValue = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
  static final _idValue = RegExp(r'^[A-Za-z0-9_-]{1,40}$');

  static DateTime? _date(Object? v) {
    if (v is! String) return null;
    final m = _dateValue.firstMatch(v.trim());
    if (m == null) return null;
    final d = DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    // Refuse les dates impossibles (31 février…).
    if (d.month != int.parse(m[2]!)) return null;
    return d;
  }

  static String? _text(Object? v) {
    if (v is! String) return null;
    final t = v.trim();
    if (t.isEmpty || t.length > maxText) return null;
    return t;
  }

  /// Texte par langue : une map { ar, fr, en } ou un seul texte.
  static Map<String, String> _texts(Object? v) {
    if (v is String) {
      final t = _text(v);
      return t == null ? const {} : {'ar': t};
    }
    if (v is! Map) return const {};
    return {
      for (final e in v.entries)
        if (e.key is String && _text(e.value) != null)
          e.key as String: _text(e.value)!,
    };
  }

  /// Lecture stricte du document. null si le format est inconnu. Les
  /// entrées mal formées sont ignorées.
  static ChallengeSettings? parse(Map<String, Object?> data) {
    final f = data['format'];
    if (f is! num || f.toInt() != format) return null;
    final builtin = <String, BuiltinControl>{};
    final b = data['builtin'];
    if (b is Map) {
      for (final e in b.entries) {
        final v = e.value;
        if (e.key is! String || v is! Map) continue;
        builtin[e.key as String] = BuiltinControl(
          enabled: v['enabled'] != false,
          from: _date(v['from']),
          to: _date(v['to']),
        );
      }
    }
    final custom = <CustomChallenge>[];
    final c = data['custom'];
    if (c is Map) {
      final ids = c.keys.whereType<String>().toList()..sort();
      for (final id in ids) {
        if (custom.length >= maxCustom) break;
        final v = c[id];
        if (v is! Map || !_idValue.hasMatch(id)) continue;
        final from = _date(v['from']);
        final to = _date(v['to']);
        final title = _texts(v['title']);
        final formulas = <TasbihFormula>[];
        final list = v['formulas'];
        if (list is List) {
          for (var i = 0; i < list.length && i < maxFormulas; i++) {
            final x = list[i];
            final ar = x is Map ? _text(x['ar']) : _text(x);
            if (ar == null) continue;
            final fid = x is Map && x['id'] is String
                ? x['id'] as String
                : '$i';
            formulas.add(
              TasbihFormula(
                fid,
                ar: ar,
                sourceAr: x is Map ? _text(x['source']) : null,
              ),
            );
          }
        }
        // Un défi sans dates, sans titre ou sans formule est ignoré.
        if (from == null || to == null || title.isEmpty || formulas.isEmpty) {
          continue;
        }
        custom.add(
          CustomChallenge(
            id: id,
            enabled: v['enabled'] != false,
            from: from,
            to: to,
            popup: v['popup'] == true,
            title: title,
            body: _texts(v['body']),
            formulas: formulas,
          ),
        );
      }
    }
    return ChallengeSettings(builtin: builtin, custom: custom);
  }
}

bool _inRange(DateTime now, DateTime? from, DateTime? to) {
  final d = DateTime(now.year, now.month, now.day);
  if (from != null && d.isBefore(from)) return false;
  if (to != null && d.isAfter(to)) return false;
  return true;
}

String _dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Contenu lu du document `config/challenges`.
class ChallengeSettings {
  const ChallengeSettings({this.builtin = const {}, this.custom = const []});

  final Map<String, BuiltinControl> builtin;
  final List<CustomChallenge> custom;

  Map<String, Object?> toJson() => {
    'format': ChallengeControl.format,
    'builtin': {
      for (final e in builtin.entries)
        e.key: {
          'enabled': e.value.enabled,
          if (e.value.from case final f?) 'from': _dateKey(f),
          if (e.value.to case final t?) 'to': _dateKey(t),
        },
    },
    'custom': {
      for (final c in custom)
        c.id: {
          'enabled': c.enabled,
          'from': _dateKey(c.from),
          'to': _dateKey(c.to),
          'popup': c.popup,
          'title': c.title,
          'body': c.body,
          'formulas': [
            for (final f in c.formulas)
              {'id': f.id, 'ar': f.ar, 'source': ?f.sourceAr},
          ],
        },
    },
  };
}

/// Réglage d'un défi de l'app : désactivé, ou limité à des dates.
class BuiltinControl {
  const BuiltinControl({this.enabled = true, this.from, this.to});

  final bool enabled;
  final DateTime? from, to;
}

/// Défi tasbih créé dans la console : des formules à compter librement
/// entre deux dates.
class CustomChallenge {
  const CustomChallenge({
    required this.id,
    required this.enabled,
    required this.from,
    required this.to,
    required this.popup,
    required this.title,
    required this.body,
    required this.formulas,
  });

  final String id;
  final bool enabled;
  final DateTime from, to;

  /// Fenêtre à l'ouverture de l'app et notification, une fois.
  final bool popup;
  final Map<String, String> title, body;
  final List<TasbihFormula> formulas;

  bool isOpen(DateTime now) => enabled && _inRange(now, from, to);

  /// Période des comptes et clé « déjà vu » : un même identifiant reprogrammé
  /// à d'autres dates repart de zéro et s'annonce de nouveau.
  String get period => 'custom:$id:${_dateKey(from)}';

  /// Texte dans la langue [lang], sinon en arabe, sinon le premier.
  static String pick(Map<String, String> texts, String lang) =>
      texts[lang] ?? texts['ar'] ?? texts.values.firstOrNull ?? '';
}

/// Clé « déjà vu » de la fenêtre d'un défi de la console.
String customSeenKey(CustomChallenge c) => 'custom-${c.period}';

final challengeControl = ChallengeControl();

Future<void> refreshChallengeControl() async {
  final prefs = await SharedPreferences.getInstance();
  await challengeControl.refresh(prefs, ChallengeControl.fetchFirestore);
}
