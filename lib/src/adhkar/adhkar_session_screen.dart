import '../app/usage_stats.dart';
import '../app/device.dart';

import 'package:material_ui/material_ui.dart';

import '../reports/reports.dart';
import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../app/settings.dart';
import '../app/share.dart';
import '../app/theme.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import 'adhkar_data.dart';
import 'adhkar_store.dart';
import 'dhikr_share.dart';
import 'my_adhkar_screen.dart' show MyDhikrBody;

String momentTitle(AppLocalizations l10n, AdhkarMoment m) => switch (m) {
  AdhkarMoment.morning => l10n.adhkarMorning,
  AdhkarMoment.evening => l10n.adhkarEvening,
};

/// Ouvre la séance du matin ou du soir.
Future<void> openAdhkarSession(BuildContext context, AdhkarMoment m) async {
  final data = await AdhkarData.load();
  final text = await quranRepository.load(appSettings.riwaya);
  if (!context.mounted) return;
  final list = data.forMoment(m);
  final first = list.indexWhere((d) => adhkarStore.countOf(m, d) < d.count);
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AdhkarSessionScreen(
        moment: m,
        items: list,
        text: text,
        initialIndex: first < 0 ? 0 : first,
      ),
    ),
  );
}

/// Une séance : un dhikr par page, on touche le compteur à chaque
/// répétition, puis on passe au suivant.
class AdhkarSessionScreen extends StatefulWidget {
  const AdhkarSessionScreen({
    super.key,
    required this.moment,
    required this.items,
    required this.text,
    this.initialIndex = 0,
  });

  final AdhkarMoment moment;
  final List<Dhikr> items;
  final QuranText text;
  final int initialIndex;

  @override
  State<AdhkarSessionScreen> createState() => _AdhkarSessionScreenState();
}

class _AdhkarSessionScreenState extends State<AdhkarSessionScreen> {
  late final PageController _pages = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _tap(Dhikr d) async {
    final finished = await adhkarStore.increment(
      widget.moment,
      d,
      widget.items,
    );
    if (finished) {
      await Device.strong();
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (mounted && _index < widget.items.length - 1) {
        await _pages.nextPage(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    } else {
      await Device.tap();
    }
  }

  @override
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.adhkar, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: adhkarStore,
      builder: (context, _) {
        final done = adhkarStore.doneCount(widget.moment, widget.items);
        final total = widget.items.length;
        final d = widget.items[_index];
        final count = adhkarStore.countOf(widget.moment, d);
        final allDone = done == total;
        return Scaffold(
          appBar: AppBar(
            title: Text(momentTitle(l10n, widget.moment)),
            actions: [
              IconButton(
                tooltip: l10n.adhkarFavorite,
                icon: Icon(
                  adhkarStore.isFavorite(d) ? Icons.star : Icons.star_border,
                  color: adhkarStore.isFavorite(d) ? ImtidadColors.gold : null,
                ),
                onPressed: () => adhkarStore.toggleFavorite(d),
              ),
              if (!d.mine)
                ReportButton(
                  kind: ReportKind.dhikr,
                  target: d.key,
                  title:
                      '${momentTitle(l10n, widget.moment)} · ${_index + 1}/$total',
                ),
              IconButton(
                tooltip: l10n.adhkarShare,
                icon: const Icon(Icons.share_outlined),
                onPressed: () => sendShare(
                  context,
                  dhikrShareText(
                    d,
                    text: widget.text,
                    riwaya: appSettings.riwaya,
                    lang: Localizations.localeOf(context).languageCode,
                    footer: l10n.shareFooter,
                    link: appShareUrl,
                  ),
                ),
              ),
              const AdhkarDisplayButton(),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(28),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          minHeight: 6,
                          value: done / total,
                          color: SectionColors.adhkar,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      l10n.adhkarDoneOf(done, total),
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: total,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) => DhikrView(
                    dhikr: widget.items[i],
                    text: widget.text,
                    position: l10n.adhkarPosition(i + 1, total),
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: allDone && count >= d.count
                      ? FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(56),
                            backgroundColor: SectionColors.adhkar,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.check_circle),
                          label: Text(l10n.adhkarSessionDone),
                          onPressed: () => Navigator.of(context).pop(),
                        )
                      : _Counter(
                          count: count,
                          goal: d.count,
                          onTap: () => _tap(d),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Gros bouton rond du compteur.
class _Counter extends StatelessWidget {
  const _Counter({
    required this.count,
    required this.goal,
    required this.onTap,
  });

  final int count;
  final int goal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final complete = count >= goal;
    return Center(
      child: SizedBox(
        width: 96,
        height: 96,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: goal == 0 ? 0 : count / goal,
              strokeWidth: 6,
              color: SectionColors.adhkar,
              backgroundColor: SectionColors.adhkar.withValues(alpha: 0.18),
            ),
            Padding(
              padding: const EdgeInsets.all(9),
              child: Material(
                shape: const CircleBorder(),
                color: complete
                    ? SectionColors.adhkar
                    : SectionColors.adhkar.withValues(alpha: 0.16),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: complete ? null : onTap,
                  child: Center(
                    child: complete
                        ? const Icon(Icons.check, color: Colors.white, size: 36)
                        : Text(
                            '$count / $goal',
                            textDirection: TextDirection.ltr,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Texte d'un dhikr : arabe, lecture en lettres latines, traduction
/// anglaise, puis mérite et source repliés.
class DhikrView extends StatelessWidget {
  const DhikrView({
    super.key,
    required this.dhikr,
    required this.text,
    this.position,
  });

  final Dhikr dhikr;
  final QuranText text;
  final String? position;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final scale = adhkarStore.textScale;
    final riwaya = appSettings.riwaya;
    final arabicStyle = TextStyle(
      fontSize: 26 * scale,
      height: 1.9,
      color: theme.colorScheme.onSurface,
    );
    final quran = dhikr.quran;
    // Les versets prennent la police de la riwaya ; le reste, Amiri (la
    // police du Complexe remplace certains signes, comme la virgule).
    const dhikrFont = dhikrFontFamily;
    final arabic = <(String, String)>[
      if (dhikr.introAr != null) (dhikr.introAr!, dhikrFont),
      if (quran != null)
        for (final p in quran.paragraphs(text, riwaya)) (p, riwaya.fontFamily)
      else
        (dhikr.ar, dhikrFont),
    ];
    final secondary = theme.colorScheme.onSurfaceVariant;
    if (dhikr.mine) {
      return MyDhikrBody(
        text: dhikr.ar,
        fadl: dhikr.fadlAr,
        times: dhikr.count,
        position: position,
        mine: true,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Row(
          children: [
            if (position != null)
              Text(position!, style: theme.textTheme.labelMedium),
            const Spacer(),
            Chip(
              visualDensity: VisualDensity.compact,
              label: Text(l10n.adhkarTimes(dhikr.count)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final (p, font) in arabic)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              p,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: arabicStyle.copyWith(fontFamily: font),
            ),
          ),
        if (adhkarStore.showTranslit && dhikr.translit.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            dhikr.translit,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontStyle: FontStyle.italic,
              fontSize: 16 * scale,
              color: SectionColors.adhkar,
            ),
          ),
        ],
        if (adhkarStore.showTranslation && dhikr.en.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            dhikr.en,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontSize: 16 * scale,
              color: secondary,
            ),
          ),
        ],
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: ExpansionTile(
            shape: const Border(),
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.adhkarVirtueSource),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              for (final t
                  in lang == 'ar'
                      ? [dhikr.fadlAr, dhikr.sourceAr]
                      : [dhikr.fadlEn, dhikr.sourceEn])
                if (t.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      t,
                      textDirection: lang == 'ar'
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
              if (quran != null)
                Text(
                  l10n.adhkarQuranOfficial,
                  style: theme.textTheme.bodySmall?.copyWith(color: secondary),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Réglages d'affichage : lecture latine, traduction, taille du texte.
class AdhkarDisplayButton extends StatelessWidget {
  const AdhkarDisplayButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return IconButton(
      tooltip: l10n.adhkarDisplay,
      icon: const Icon(Icons.text_fields),
      onPressed: () => showPopupSheet<void>(
        context,
        title: l10n.adhkarDisplay,
        builder: (context) => ListenableBuilder(
          listenable: adhkarStore,
          builder: (context, _) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  value: adhkarStore.showTranslit,
                  title: Text(l10n.adhkarShowTranslit),
                  onChanged: (v) => adhkarStore.setDisplay(translit: v),
                ),
                SwitchListTile(
                  value: adhkarStore.showTranslation,
                  title: Text(l10n.adhkarShowTranslation),
                  onChanged: (v) => adhkarStore.setDisplay(translation: v),
                ),
                ListTile(
                  title: Text(l10n.adhkarTextSize),
                  subtitle: Slider(
                    value: adhkarStore.textScale,
                    min: 0.8,
                    max: 1.6,
                    divisions: 8,
                    onChanged: (v) => adhkarStore.setDisplay(scale: v),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
