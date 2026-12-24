import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../app/hijri_date.dart';
import '../app/official_hijri.dart';

/// Pays proposés, avec leur nom (ar, fr, en). Le Maroc d'abord.
const adminHijriCountries = <String, (String, String, String)>{
  'MA': ('المغرب', 'Maroc', 'Morocco'),
  'DZ': ('الجزائر', 'Algérie', 'Algeria'),
  'TN': ('تونس', 'Tunisie', 'Tunisia'),
  'LY': ('ليبيا', 'Libye', 'Libya'),
  'MR': ('موريتانيا', 'Mauritanie', 'Mauritania'),
  'EG': ('مصر', 'Égypte', 'Egypt'),
  'SD': ('السودان', 'Soudan', 'Sudan'),
  'SA': ('السعودية', 'Arabie saoudite', 'Saudi Arabia'),
  'AE': ('الإمارات', 'Émirats arabes unis', 'United Arab Emirates'),
  'QA': ('قطر', 'Qatar', 'Qatar'),
  'KW': ('الكويت', 'Koweït', 'Kuwait'),
  'BH': ('البحرين', 'Bahreïn', 'Bahrain'),
  'OM': ('عُمان', 'Oman', 'Oman'),
  'YE': ('اليمن', 'Yémen', 'Yemen'),
  'JO': ('الأردن', 'Jordanie', 'Jordan'),
  'PS': ('فلسطين', 'Palestine', 'Palestine'),
  'LB': ('لبنان', 'Liban', 'Lebanon'),
  'SY': ('سوريا', 'Syrie', 'Syria'),
  'IQ': ('العراق', 'Irak', 'Iraq'),
  'TR': ('تركيا', 'Turquie', 'Turkey'),
  'SN': ('السنغال', 'Sénégal', 'Senegal'),
  'ML': ('مالي', 'Mali', 'Mali'),
  'NE': ('النيجر', 'Niger', 'Niger'),
  'NG': ('نيجيريا', 'Nigeria', 'Nigeria'),
  'PK': ('باكستان', 'Pakistan', 'Pakistan'),
  'BD': ('بنغلاديش', 'Bangladesh', 'Bangladesh'),
  'IN': ('الهند', 'Inde', 'India'),
  'ID': ('إندونيسيا', 'Indonésie', 'Indonesia'),
  'MY': ('ماليزيا', 'Malaisie', 'Malaysia'),
  'FR': ('فرنسا', 'France', 'France'),
  'BE': ('بلجيكا', 'Belgique', 'Belgium'),
  'NL': ('هولندا', 'Pays-Bas', 'Netherlands'),
  'DE': ('ألمانيا', 'Allemagne', 'Germany'),
  'ES': ('إسبانيا', 'Espagne', 'Spain'),
  'IT': ('إيطاليا', 'Italie', 'Italy'),
  'CH': ('سويسرا', 'Suisse', 'Switzerland'),
  'GB': ('المملكة المتحدة', 'Royaume-Uni', 'United Kingdom'),
  'CA': ('كندا', 'Canada', 'Canada'),
  'US': ('الولايات المتحدة', 'États-Unis', 'United States'),
};

/// Mois à fixer et dates proposées.
typedef HijriChoice = ({List<OfficialMonth> options, bool computed});

/// Prochain mois à fixer d'après les mois déjà connus [months] (triés) :
/// le mois qui suit le dernier, 29 ou 30 jours après son début. Sans date
/// récente, le mois en cours du calendrier calculé, à un ou deux jours près.
/// null si le mois à venir est déjà fixé.
HijriChoice? nextHijriChoice(List<OfficialMonth> months, DateTime today) {
  final day = DateTime.utc(today.year, today.month, today.day);
  DateTime plus(DateTime d, int n) => DateTime.utc(d.year, d.month, d.day + n);
  if (months.isNotEmpty) {
    final last = months.last;
    if (last.start.isAfter(day)) return null;
    if (day.difference(last.start).inDays < 59) {
      final n = last.next;
      return (
        options: [
          for (final len in [29, 30])
            OfficialMonth(n.year, n.month, plus(last.start, len)),
        ],
        computed: false,
      );
    }
  }
  final h = HijriCalendar.fromDate(DateTime(day.year, day.month, day.day, 12));
  final start = plus(day, 1 - h.hDay);
  return (
    options: [
      for (final d in [-1, 0, 1, 2])
        OfficialMonth(h.hYear, h.hMonth, plus(start, d)),
    ],
    computed: true,
  );
}

/// Onglet « Date hégirienne » de l'écran Admin : 1er jour de chaque mois,
/// pays par pays (document Firestore `config/hijri`, écrit seulement par
/// l'admin).
class AdminHijriTab extends StatefulWidget {
  const AdminHijriTab({super.key, this.save = OfficialHijri.save, this.now});

  /// Enregistrement (remplacé dans les tests).
  final Future<void> Function(String country, OfficialMonth m, {bool remove})
  save;

  /// Date du jour (remplacée dans les tests).
  final DateTime? now;

  @override
  State<AdminHijriTab> createState() => _AdminHijriTabState();
}

class _AdminHijriTabState extends State<AdminHijriTab> {
  String _country = adminHijriCountries.keys.first;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    refreshOfficialHijri().catchError((_) {});
  }

  String _name(String code, String lang) {
    final n = adminHijriCountries[code];
    if (n == null) return code;
    return switch (lang) {
      'ar' => n.$1,
      'fr' => n.$2,
      _ => n.$3,
    };
  }

  Future<void> _apply(
    OfficialMonth m, {
    required String title,
    required String body,
    required String action,
    bool remove = false,
  }) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final country = _country;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => PopupDialog(
        icon: Icons.calendar_month_outlined,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.save(country, m, remove: remove);
      messenger.showSnackBar(SnackBar(content: Text(l10n.adminHijriSaved)));
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.adminChallengesError)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    final format = DateFormat.yMMMMEEEEd(lang);
    String monthOf(OfficialMonth m) =>
        '${hijriMonthName(m.hMonth, lang)} ${m.hYear}';
    return ListenableBuilder(
      listenable: officialHijri,
      builder: (context, _) {
        final months = officialHijri.monthsFor(_country);
        final choice = nextHijriChoice(months, widget.now ?? DateTime.now());
        final name = _name(_country, lang);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              l10n.adminHijriHelp,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _country,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: l10n.adminHijriCountry,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final c in adminHijriCountries.keys)
                  DropdownMenuItem(value: c, child: Text(_name(c, lang))),
              ],
              onChanged: _saving ? null : (c) => setState(() => _country = c!),
            ),
            if (_saving) const LinearProgressIndicator(),
            const SizedBox(height: 16),
            if (choice != null) ...[
              Text(
                l10n.adminHijriChoose(monthOf(choice.options.first)),
                style: theme.textTheme.titleMedium,
              ),
              for (final (i, m) in choice.options.indexed)
                Card(
                  child: ListTile(
                    title: Text(format.format(m.start)),
                    subtitle: choice.computed
                        ? (i == 1 ? Text(l10n.adminHijriComputed) : null)
                        : Text(l10n.adminHijriLength(29 + i)),
                    trailing: const Icon(Icons.chevron_right),
                    enabled: !_saving,
                    onTap: () => _apply(
                      m,
                      title: l10n.adminHijriConfirm,
                      body: l10n.adminHijriConfirmBody(
                        monthOf(m),
                        format.format(m.start),
                        name,
                      ),
                      action: l10n.adminHijriSave,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
            ],
            Text(l10n.adminHijriFixed, style: theme.textTheme.titleMedium),
            if (months.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(l10n.adminHijriNone),
              ),
            for (final m in months.reversed.take(12))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(monthOf(m)),
                subtitle: Text(format.format(m.start)),
                // Seule la dernière date se corrige : on la retire, puis on
                // choisit l'autre jour.
                trailing: m == months.last
                    ? IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: l10n.adminHijriRemove,
                        onPressed: _saving
                            ? null
                            : () => _apply(
                                m,
                                title: l10n.adminHijriRemove,
                                body: l10n.adminHijriRemoveBody(
                                  monthOf(m),
                                  format.format(m.start),
                                  name,
                                ),
                                action: l10n.adminHijriRemove,
                                remove: true,
                              ),
                      )
                    : null,
              ),
          ],
        );
      },
    );
  }
}
