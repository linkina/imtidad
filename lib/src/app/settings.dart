import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../quran/quran_repository.dart';
import 'device.dart';
import 'official_hijri.dart';
import '../ramadan/ramadan_test_mode.dart';
import '../siyam/siyam_store.dart' show realHijriOf;
import '../tafsir/tafsir_repository.dart';

/// Sections qui peuvent avoir leur onglet en bas de l'écran. L'Accueil et
/// « Plus » sont toujours là ; une section non choisie s'ouvre depuis
/// « Plus », sans rappel.
enum AppSection { quran, wird, hifz, adhkar, siyam }

/// Réglages de l'utilisateur, gardés sur l'appareil.
class AppSettings extends ChangeNotifier {
  AppSettings(this._prefs);

  final SharedPreferences _prefs;

  static Future<AppSettings> open() async {
    final settings = AppSettings(await SharedPreferences.getInstance());
    hijriTestShiftDays = settings._prefs.getInt(_testShiftKey) ?? 0;
    return settings;
  }

  static const _localeKey = 'settings.locale';
  static const _riwayaKey = 'settings.riwaya';
  static const _hijriKey = 'settings.hijriAdjust';
  static const _hijriOfficialKey = 'settings.hijriOfficialAdjust';
  static const _themeKey = 'settings.themeMode';
  static const _quranScaleKey = 'settings.quranScale';

  /// Code de langue choisi (ar, fr, en), ou null pour suivre le téléphone.
  String? get localeCode => _prefs.getString(_localeKey);

  Future<void> setLocaleCode(String? code) async {
    code == null
        ? await _prefs.remove(_localeKey)
        : await _prefs.setString(_localeKey, code);
    notifyListeners();
  }

  /// Riwaya choisie en haut de l'écran (Hafs par défaut).
  Riwaya get riwaya => Riwaya.values.firstWhere(
    (r) => r.name == _prefs.getString(_riwayaKey),
    orElse: () => Riwaya.hafs,
  );

  Future<void> setRiwaya(Riwaya r) async {
    await _prefs.setString(_riwayaKey, r.name);
    notifyListeners();
  }

  /// Décalage manuel de la date hégirienne (−2 à +2 jours). Celui qui
  /// corrige la date officielle du pays est gardé à part et part de 0 : un
  /// ancien décalage du calendrier calculé corrigerait deux fois.
  int get hijriAdjust => _prefs.getInt(_activeHijriKey) ?? 0;

  Future<void> setHijriAdjust(int days) async {
    await _prefs.setInt(_activeHijriKey, days.clamp(-2, 2));
    notifyListeners();
  }

  String get _activeHijriKey => officialHijri.lookup(DateTime.now()) == null
      ? _hijriKey
      : _hijriOfficialKey;

  /// Les dates officielles du pays ont changé : tout l'affichage suit.
  void calendarChanged() => notifyListeners();

  /// Mode clair, sombre (mode nuit) ou celui du téléphone.
  ThemeMode get themeMode => ThemeMode.values.firstWhere(
    (m) => m.name == _prefs.getString(_themeKey),
    // Suit le réglage du téléphone par défaut (choix de Sarah).
    orElse: () => ThemeMode.system,
  );

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setString(_themeKey, mode.name);
    notifyListeners();
  }

  /// Taille du texte du Coran (1 = normale, de 0,8 à 2).
  double get quranScale => _prefs.getDouble(_quranScaleKey) ?? 1;

  Future<void> setQuranScale(double scale) async {
    await _prefs.setDouble(_quranScaleKey, scale.clamp(0.8, 2.0));
    notifyListeners();
  }

  /// Colore, dans la lecture, les versets qui ont des versets similaires.
  /// Activé par défaut.
  bool get colorSimilar => _prefs.getBool('settings.colorSimilar') ?? true;

  Future<void> setColorSimilar(bool value) async {
    await _prefs.setBool('settings.colorSimilar', value);
    notifyListeners();
  }

  /// Tafsir choisi, ou null pour suivre la langue de l'app.
  TafsirEdition? get tafsirEdition =>
      TafsirEdition.values.asNameMap()[_prefs.getString('settings.tafsir')];

  Future<void> setTafsirEdition(TafsirEdition edition) async {
    await _prefs.setString('settings.tafsir', edition.name);
    notifyListeners();
  }

  /// Écran toujours allumé tant que l'app est ouverte (lecture, écoute).
  /// Activé par défaut.
  bool get keepScreenOn => _prefs.getBool('settings.keepScreenOn') ?? true;

  Future<void> setKeepScreenOn(bool value) async {
    await _prefs.setBool('settings.keepScreenOn', value);
    await Device.keepScreenOn(value);
    notifyListeners();
  }

  /// Vrai une fois la présentation et la configuration terminées.
  /// Premier jour d'utilisation (« Mon avancement »), noté à la première
  /// ouverture.
  DateTime get startDate {
    final s = _prefs.getString('settings.startDate');
    if (s != null) return DateTime.parse(s);
    final n = DateTime.now();
    final d = DateTime(n.year, n.month, n.day);
    _prefs.setString('settings.startDate', d.toIso8601String());
    return d;
  }

  // ---- Rappels (hors prières) ----

  /// Mode calme : au plus [calmMax] rappels par jour (les prières ne
  /// comptent pas).
  bool get calm => _prefs.getBool('remind.calm') ?? false;
  int get calmMax => _prefs.getInt('remind.calmMax') ?? 2;
  bool get remindKahf => _prefs.getBool('remind.kahf') ?? false;
  int get kahfMinutes => _prefs.getInt('remind.kahfMinutes') ?? 10 * 60;
  bool get remindMulk => _prefs.getBool('remind.mulk') ?? false;

  /// Événements : annonces des mois sacrés et des défis, vœux de l'Aïd.
  /// Éteint pour une nouvelle installation (voir [quietDefaultsApplied]) ;
  /// resté allumé pour ceux qui avaient déjà l'app.
  bool get remindEvents => _prefs.getBool('remind.events') ?? true;

  /// Heure fixe choisie pour le rappel d'Al-Mulk, ou null : le rappel suit
  /// alors l'Isha de la ville.
  int? get mulkMinutes => _prefs.getInt('remind.mulkMinutes');

  /// Le rappel d'Al-Mulk suit de nouveau l'Isha.
  Future<void> followIshaForMulk() async {
    await _prefs.remove('remind.mulkMinutes');
    notifyListeners();
  }

  Future<void> setReminderPrefs({
    bool? calm,
    int? calmMax,
    bool? kahf,
    int? kahfMinutes,
    bool? mulk,
    int? mulkMinutes,
    bool? events,
  }) async {
    if (calm != null) await _prefs.setBool('remind.calm', calm);
    if (calmMax != null) await _prefs.setInt('remind.calmMax', calmMax);
    if (kahf != null) await _prefs.setBool('remind.kahf', kahf);
    if (kahfMinutes != null) {
      await _prefs.setInt('remind.kahfMinutes', kahfMinutes);
    }
    if (mulk != null) await _prefs.setBool('remind.mulk', mulk);
    if (events != null) await _prefs.setBool('remind.events', events);
    if (mulkMinutes != null) {
      await _prefs.setInt('remind.mulkMinutes', mulkMinutes);
    }
    notifyListeners();
  }

  /// Décor de Ramadan (fanous et lumières), affiché pendant le mois.
  bool get ramadanDecor => _prefs.getBool('settings.ramadanDecor') ?? true;

  Future<void> setRamadanDecor(bool value) async {
    await _prefs.setBool('settings.ramadanDecor', value);
    notifyListeners();
  }

  // TEMPORAIRE : jour de Ramadan simulé pour le test (null : arrêté).
  static const _testDayKey = 'settings.testRamadanDay';
  static const _testShiftKey = 'settings.testRamadanShift';
  static const _testMonthKey = 'settings.testHijriMonth';

  int? get testRamadanDay => _prefs.getInt(_testDayKey);

  /// Mois hégirien du jour simulé : 9 (Ramadan) ou 12 (Dhul-Hijja).
  int get testHijriMonth => _prefs.getInt(_testMonthKey) ?? 9;

  Future<void> setTestRamadanDay(
    int? day, {
    int month = 9,
    DateTime? today,
  }) async {
    final shift = day == null
        ? null
        : ramadanTestShift(day, today ?? DateTime.now(), (d) {
            final h = realHijriOf(d, hijriAdjust);
            return (hMonth: h.hMonth, hDay: h.hDay);
          }, month: month);
    // Chaque jour simulé peut montrer sa fenêtre d'annonce.
    await _prefs.remove(_seenEventsKey);
    await _prefs.remove(_whiteDaysShownKey);
    if (shift == null) {
      await _prefs.remove(_testDayKey);
      await _prefs.remove(_testShiftKey);
      await _prefs.remove(_testMonthKey);
      hijriTestShiftDays = 0;
    } else {
      await _prefs.setInt(_testDayKey, day!);
      await _prefs.setInt(_testShiftKey, shift);
      await _prefs.setInt(_testMonthKey, month);
      hijriTestShiftDays = shift;
    }
    notifyListeners();
  }

  static const _seenEventsKey = 'settings.seenEvents';

  /// Fenêtres d'annonce déjà montrées (événement-année hégirienne).
  Set<String> get seenEvents =>
      (_prefs.getStringList(_seenEventsKey) ?? const <String>[]).toSet();

  Future<void> markEventsSeen(Iterable<String> keys) async {
    final all = {...seenEvents, ...keys}.toList()..sort();
    // Quelques années suffisent.
    await _prefs.setStringList(
      _seenEventsKey,
      all.length > 40 ? all.sublist(all.length - 40) : all,
    );
  }

  // ---- Fenêtre des jours blancs ----

  static const _whiteDaysPopupKey = 'settings.whiteDaysPopup';
  static const _whiteDaysShownKey = 'settings.whiteDaysShown';

  /// Fenêtre des jours blancs (12 au 15 du mois hégirien), activée par
  /// défaut.
  bool get whiteDaysPopup => _prefs.getBool(_whiteDaysPopupKey) ?? true;

  Future<void> setWhiteDaysPopup(bool value) async {
    await _prefs.setBool(_whiteDaysPopupKey, value);
    notifyListeners();
  }

  /// Dernier jour (aaaa-mm-jj) où la fenêtre des jours blancs a été montrée.
  String? get whiteDaysShownDay => _prefs.getString(_whiteDaysShownKey);

  Future<void> markWhiteDaysShown(String day) =>
      _prefs.setString(_whiteDaysShownKey, day);

  // ---- Fenêtre d'Al-Kahf ----

  static const _kahfPopupKey = 'settings.kahfPopup';
  static const _kahfShownKey = 'settings.kahfPopupShown';

  /// Fenêtre « sourate Al-Kahf » du vendredi, activée par défaut.
  bool get kahfPopup => _prefs.getBool(_kahfPopupKey) ?? true;

  Future<void> setKahfPopup(bool value) async {
    await _prefs.setBool(_kahfPopupKey, value);
    notifyListeners();
  }

  /// Dernier vendredi (aaaa-mm-jj) où la fenêtre d'Al-Kahf a été montrée.
  String? get kahfPopupShownDay => _prefs.getString(_kahfShownKey);

  Future<void> markKahfPopupShown(String day) =>
      _prefs.setString(_kahfShownKey, day);

  // ---- Widgets d'écran d'accueil ----

  /// Options du grand widget, et objectifs de l'app sur le widget des
  /// objectifs : `hijri`, `today`, `streak`, `goalWird`, `goalMorning`,
  /// `goalEvening` (tous affichés par défaut).
  bool widgetOption(String name) => _prefs.getBool('widget.$name') ?? true;

  Future<void> setWidgetOption(String name, bool value) async {
    await _prefs.setBool('widget.$name', value);
    notifyListeners();
  }

  static const _widgetGoalsKey = 'widget.goals';

  /// Objectifs écrits par l'utilisateur pour le widget : (identifiant,
  /// texte).
  List<(String, String)> get widgetGoals => [
    for (final line in _prefs.getStringList(_widgetGoalsKey) ?? const [])
      if (line.contains('\t'))
        (
          line.substring(0, line.indexOf('\t')),
          line.substring(line.indexOf('\t') + 1),
        ),
  ];

  Future<void> _saveWidgetGoals(List<(String, String)> goals) async {
    await _prefs.setStringList(_widgetGoalsKey, [
      for (final (id, label) in goals) '$id\t$label',
    ]);
    notifyListeners();
  }

  /// Ajoute un objectif (texte sur une ligne, sans tabulation).
  Future<void> addWidgetGoal(String label) async {
    final text = label.replaceAll(RegExp(r'[\t\n\r]+'), ' ').trim();
    if (text.isEmpty) return;
    final next = _prefs.getInt('widget.goalNext') ?? 1;
    await _prefs.setInt('widget.goalNext', next + 1);
    await _saveWidgetGoals([...widgetGoals, ('c$next', text)]);
  }

  Future<void> removeWidgetGoal(String id) =>
      _saveWidgetGoals([...widgetGoals.where((g) => g.$1 != id)]);

  // ---- Sections affichées ----

  static const _sectionsKey = 'settings.sections';
  static const _sectionsQuranKey = 'settings.sections.quran';

  /// Sections qui ont leur onglet, dans l'ordre de la barre du bas. Toutes
  /// tant que rien n'a été choisi (installations d'avant ce réglage).
  List<AppSection> get sections {
    final saved = _prefs.getStringList(_sectionsKey);
    if (saved == null) return AppSection.values;
    // Section Coran arrivée après « Mes sections » : ajoutée une fois pour
    // qui avait déjà fait son choix, tant qu'il n'a pas rechoisi.
    final quranChosen = _prefs.getBool(_sectionsQuranKey) ?? false;
    return [
      for (final s in AppSection.values)
        if (saved.contains(s.name) || (s == AppSection.quran && !quranChosen))
          s,
    ];
  }

  bool shows(AppSection s) => sections.contains(s);

  Future<void> setSections(Iterable<AppSection> shown) async {
    await _prefs.setStringList(_sectionsKey, [for (final s in shown) s.name]);
    await _prefs.setBool(_sectionsQuranKey, true);
    notifyListeners();
  }

  /// Vrai une fois les rappels éteints pour une nouvelle installation
  /// (aucune notification tant que la personne n'en choisit pas).
  bool get quietDefaultsApplied =>
      _prefs.getBool('settings.quietDefaults') ?? false;

  Future<void> markQuietDefaultsApplied() =>
      _prefs.setBool('settings.quietDefaults', true);

  bool get onboarded => _prefs.getBool('settings.onboarded') ?? false;

  Future<void> setOnboarded() async {
    await _prefs.setBool('settings.onboarded', true);
    notifyListeners();
  }

  /// Dernière page ouverte en lecture libre, par riwaya.
  int lastFreePage(Riwaya r) => _prefs.getInt('reader.lastPage.${r.name}') ?? 1;

  Future<void> setLastFreePage(Riwaya r, int page) =>
      _prefs.setInt('reader.lastPage.${r.name}', page);
}

/// Instance partagée, ouverte au démarrage.
late AppSettings appSettings;
