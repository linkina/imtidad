import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:timezone/timezone.dart' as tz;

import '../adhkar/adhkar_data.dart';
import '../adhkar/adhkar_store.dart';
import '../prayer/prayer_settings.dart';
import '../prayer/prayer_times.dart';

/// Widgets d'écran d'accueil d'Android (classes du dossier
/// android/app/src/main/kotlin/com/imtidad/app).
enum ImtidadWidget {
  small('ImtidadSmallWidgetProvider'),
  medium('ImtidadMediumWidgetProvider'),
  large('ImtidadWidgetProvider'),
  adhkar('ImtidadAdhkarWidgetProvider'),
  tasbih('ImtidadTasbihWidgetProvider'),
  goals('ImtidadGoalsWidgetProvider');

  const ImtidadWidget(this.className);

  final String className;

  String get qualifiedName => 'com.imtidad.app.$className';
}

/// Jour « aaaa-mm-jj » des adhkar et des objectifs (il commence à 4 h),
/// le même que celui que calculent les widgets.
String widgetDay(DateTime t) {
  final d = adhkarDay(t);
  return '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

/// Texte d'adhkar pour un moment : titre, avancement du jour, texte d'un
/// nouveau jour (rien de fait), pourcentage.
class AdhkarWidgetLine {
  const AdhkarWidgetLine({
    required this.title,
    required this.line,
    required this.fresh,
    required this.percent,
  });

  final String title;
  final String line;
  final String fresh;
  final int percent;
}

/// Objectif du widget des objectifs. Ceux de l'app ([auto]) sont cochés
/// d'après l'app et ouvrent [link] ; les autres se cochent sur le widget.
class WidgetGoal {
  const WidgetGoal({
    required this.id,
    required this.label,
    this.auto = false,
    this.done = false,
    this.link = '',
  });

  final String id;
  final String label;
  final bool auto;
  final bool done;
  final String link;
}

/// Tout ce que les widgets affichent.
class WidgetData {
  const WidgetData({
    required this.hijri,
    required this.prayers,
    required this.noPrayer,
    required this.wird,
    required this.wirdPercent,
    this.streak = 0,
    this.options = const {},
    this.adhkar = const {},
    this.adhkarSlots = const [],
    this.day = '',
    this.tasbihLabel = '',
    this.tasbihCount = 0,
    this.tasbihGoal = 0,
    this.goalsTitle = '',
    this.goalsEmpty = '',
    this.goals = const [],
  });

  final String hijri;

  /// Prières des prochains jours, passées comprises pour aujourd'hui :
  /// (heure, nom, heure affichée).
  final List<(DateTime, String, String)> prayers;

  /// Texte quand aucune prière n'est connue (pas de ville).
  final String noPrayer;
  final String wird;
  final int wirdPercent;
  final int streak;

  /// Options du grand widget (hijri, today, streak).
  final Map<String, bool> options;
  final Map<AdhkarMoment, AdhkarWidgetLine> adhkar;

  /// Passages d'un moment des adhkar à l'autre.
  final List<(DateTime, AdhkarMoment)> adhkarSlots;

  /// Jour (voir [widgetDay]) où ces données ont été calculées.
  final String day;
  final String tasbihLabel;
  final int tasbihCount;
  final int tasbihGoal;
  final String goalsTitle;
  final String goalsEmpty;
  final List<WidgetGoal> goals;

  static String _clean(String s) =>
      s.replaceAll(RegExp(r'[;|\s]+'), ' ').trim();

  /// Valeurs enregistrées pour les widgets (lues par le code Kotlin).
  Map<String, String> toPrefs() => {
    'hijri': hijri,
    'prayer_list': [
      for (final (t, name, time) in prayers)
        '${t.millisecondsSinceEpoch}|${_clean(name)}|${_clean(time)}',
    ].join(';'),
    'no_prayer': noPrayer,
    'wird': wird,
    'wird_pct': '$wirdPercent',
    'streak': '$streak',
    'opt_hijri': (options['hijri'] ?? true) ? '1' : '0',
    'opt_today': (options['today'] ?? true) ? '1' : '0',
    'opt_streak': (options['streak'] ?? true) ? '1' : '0',
    for (final MapEntry(key: m, value: a) in adhkar.entries) ...{
      'adhkar_${m.name}_title': a.title,
      'adhkar_${m.name}_line': a.line,
      'adhkar_${m.name}_fresh': a.fresh,
      'adhkar_${m.name}_pct': '${a.percent}',
    },
    'adhkar_slots': [
      for (final (t, m) in adhkarSlots) '${t.millisecondsSinceEpoch}|${m.name}',
    ].join(';'),
    'adhkar_day': day,
    'tasbih_label': tasbihLabel,
    'tasbih_count': '$tasbihCount',
    'tasbih_goal': '$tasbihGoal',
    'goals_title': goalsTitle,
    'goals_empty': goalsEmpty,
    'goals': [
      for (final g in goals)
        [
          _clean(g.id),
          _clean(g.label),
          g.auto ? 'auto' : 'mine',
          g.done ? '1' : '0',
          g.link,
        ].join('\t'),
    ].join('\n'),
    'goals_day': day,
  };

  /// Heures où un widget doit se redessiner sans l'app : passage d'une
  /// prière, d'un moment des adhkar, d'un jour à l'autre.
  List<DateTime> refreshTimes(ImtidadWidget w, DateTime now) {
    final today = adhkarDay(now);
    final dayStarts = [
      for (var d = 1; d <= 3; d++)
        DateTime(today.year, today.month, today.day + d, adhkarDayStartHour),
    ];
    final midnights = [
      for (var d = 1; d <= 3; d++) DateTime(now.year, now.month, now.day + d),
    ];
    final prayerTimes = [
      for (final (t, _, _) in prayers) t.add(const Duration(seconds: 1)),
    ];
    final times = switch (w) {
      ImtidadWidget.small || ImtidadWidget.medium => prayerTimes,
      ImtidadWidget.large => [...prayerTimes, ...midnights],
      ImtidadWidget.adhkar => [
        for (final (t, _) in adhkarSlots) t.add(const Duration(seconds: 1)),
        ...dayStarts,
      ],
      ImtidadWidget.goals => dayStarts,
      ImtidadWidget.tasbih => const <DateTime>[],
    };
    return [...times.where((t) => t.isAfter(now))]..sort();
  }
}

/// Prières (hors lever du soleil) d'aujourd'hui et des jours suivants,
/// passées comprises.
List<(tz.TZDateTime, PrayerName)> widgetPrayers(
  PrayerSettings settings,
  DateTime now, {
  int days = 3,
}) {
  final city = settings.city;
  if (city == null) return const [];
  final today = todayIn(city, now);
  return [
    for (var d = 0; d < days; d++)
      for (final p in PrayerName.values)
        if (p != PrayerName.sunrise)
          (
            computeWithSettings(
              city,
              today.add(Duration(days: d)),
              settings,
            )[p],
            p,
          ),
  ];
}

/// Passages du matin au soir pour les adhkar, de la veille au surlendemain :
/// le matin à partir de 4 h, le soir à partir de l'Asr ([asrOf], sinon
/// 15 h).
List<(DateTime, AdhkarMoment)> adhkarSlots(
  DateTime now,
  DateTime? Function(DateTime day) asrOf,
) {
  final first = adhkarDay(now).subtract(const Duration(days: 1));
  final slots = <(DateTime, AdhkarMoment)>[];
  for (var d = 0; d < 4; d++) {
    final day = DateTime(first.year, first.month, first.day + d);
    slots
      ..add((
        DateTime(day.year, day.month, day.day, adhkarDayStartHour),
        AdhkarMoment.morning,
      ))
      ..add((
        asrOf(day) ?? DateTime(day.year, day.month, day.day, 15),
        AdhkarMoment.evening,
      ));
  }
  return slots;
}

abstract final class HomeWidgetSync {
  static String? _last;

  /// Widgets : Android seulement (iPhone : plus tard, repensés).
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Sur iPhone, on ne parle pas des widgets tant qu'ils n'existent pas.
  static bool get hidden =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static Future<void> update(WidgetData data, {DateTime? now}) async {
    if (!supported) return;
    final prefs = data.toPrefs();
    final key = prefs.entries.map((e) => '${e.key}=${e.value}').join('\n');
    if (key == _last) return;
    _last = key;
    for (final e in prefs.entries) {
      await HomeWidget.saveWidgetData<String>(e.key, e.value);
    }
    final at = now ?? DateTime.now();
    for (final w in ImtidadWidget.values) {
      try {
        await HomeWidget.updateWidget(qualifiedAndroidName: w.qualifiedName);
        await HomeWidget.scheduleWidgetUpdates(
          data.refreshTimes(w, at),
          qualifiedAndroidName: w.qualifiedName,
        );
      } catch (_) {
        // Un widget qui ne se met pas à jour ne doit pas bloquer les autres.
      }
    }
  }

  /// Appuis faits sur le compteur du widget depuis la dernière fois ; ils
  /// sont retirés du compte en attente.
  static Future<int> takeTasbihPending() async {
    if (!supported) return 0;
    final raw = await HomeWidget.getWidgetData<String>('tasbih_pending');
    final n = int.tryParse(raw ?? '') ?? 0;
    if (n <= 0) return 0;
    // Les appuis faits pendant ce temps restent en attente.
    final again = await HomeWidget.getWidgetData<String>('tasbih_pending');
    final left = (int.tryParse(again ?? '') ?? n) - n;
    await HomeWidget.saveWidgetData<String>(
      'tasbih_pending',
      '${left < 0 ? 0 : left}',
    );
    return n;
  }

  /// Objectifs de l'utilisateur cochés sur le widget aujourd'hui.
  static Future<Set<String>> goalsDone(DateTime now) async {
    if (!supported) return const {};
    try {
      final raw = await HomeWidget.getWidgetData<String>(
        'goals_done_${widgetDay(now)}',
      );
      return {...?raw?.split(',').where((s) => s.isNotEmpty)};
    } catch (_) {
      return const {};
    }
  }

  /// Ajout direct d'un widget à l'écran d'accueil, si le téléphone le
  /// permet.
  static Future<bool> canPin() async {
    if (!supported) return false;
    try {
      return await HomeWidget.isRequestPinWidgetSupported() ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> pin(ImtidadWidget w) =>
      HomeWidget.requestPinWidget(qualifiedAndroidName: w.qualifiedName);

  /// Liens ouverts depuis un widget (imtidad://wird, …) : celui qui a
  /// lancé l'app, puis les suivants.
  static Stream<Uri> launches() async* {
    if (!supported) return;
    try {
      final first = await HomeWidget.initiallyLaunchedFromHomeWidget();
      if (first != null) yield first;
    } catch (_) {
      // Pas de widget sur cette plateforme.
      return;
    }
    yield* HomeWidget.widgetClicked
        .handleError((Object _) {})
        .where((u) => u != null)
        .cast<Uri>();
  }
}
