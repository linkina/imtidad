import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/compact_ui.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../adhkar/adhkar_store.dart';
import '../adhkar/adhkar_tab.dart';
import '../hifz/hifz_store.dart';
import '../hifz/hifz_tab.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../ramadan/ramadan_ui.dart';
import '../ramadan/ramadan_wird.dart';
import '../reader/mushaf_reader_screen.dart';
import '../reader/verse_reader_screen.dart';
import '../siyam/siyam_store.dart';
import '../siyam/siyam_tab.dart';
import '../wird/wird_store.dart';
import '../wird/wird_tab.dart';
import 'challenge_art.dart';
import 'challenge_control.dart';
import 'challenges.dart';
import 'dhul_hijja.dart';
import 'dhul_hijja_screen.dart';
import 'laylat_qadr.dart';
import 'laylat_qadr_screen.dart';
import 'dhikr_challenge_screens.dart';
import 'dhikr_challenges.dart';
import 'month_tasbih_screens.dart';

export '../ramadan/ramadan_ui.dart' show RamadanWirdCard;

String challengeName(AppLocalizations l10n, ChallengeId id) => switch (id) {
  ChallengeId.kahf => l10n.challengeKahf,
  ChallengeId.mulk => l10n.challengeMulk,
  ChallengeId.ramadanKhatma => l10n.challengeRamadanKhatma,
  ChallengeId.laylatQadr => l10n.challengeLaylatQadr,
  ChallengeId.hifzWeek => l10n.challengeHifzWeek,
  ChallengeId.hifzDay => l10n.challengeHifzDay,
  ChallengeId.adhkarWeek => l10n.challengeAdhkarWeek,
  ChallengeId.salawat => l10n.challengeSalawat,
  ChallengeId.kursi => l10n.challengeKursi,
  ChallengeId.dhulHijja => l10n.challengeDhulHijja,
  ChallengeId.sacredTasbih => l10n.challengeSacredTasbih,
  ChallengeId.shawwal => l10n.challengeShawwal,
  ChallengeId.arafa => l10n.challengeArafa,
  ChallengeId.ashura => l10n.challengeAshura,
};

String challengeWhen(AppLocalizations l10n, ChallengeId id) => switch (id) {
  ChallengeId.kahf => l10n.challengeKahfWhen,
  ChallengeId.mulk => l10n.challengeMulkWhen,
  ChallengeId.ramadanKhatma => l10n.challengeRamadanKhatmaWhen,
  ChallengeId.laylatQadr => l10n.challengeLaylatQadrWhen,
  ChallengeId.hifzWeek => l10n.challengeHifzWeekWhen,
  ChallengeId.hifzDay => l10n.challengeHifzDayWhen,
  ChallengeId.adhkarWeek => l10n.challengeAdhkarWeekWhen,
  ChallengeId.salawat => l10n.challengeSalawatWhen,
  ChallengeId.kursi => l10n.challengeKursiWhen,
  ChallengeId.dhulHijja => l10n.challengeDhulHijjaWhen,
  ChallengeId.sacredTasbih => l10n.challengeSacredTasbihWhen,
  ChallengeId.shawwal => l10n.challengeShawwalWhen,
  ChallengeId.arafa => l10n.challengeArafaWhen,
  ChallengeId.ashura => l10n.challengeAshuraWhen,
};

String tabTitle(AppLocalizations l10n, ChallengeTab tab) => switch (tab) {
  ChallengeTab.wird => l10n.challengesWird,
  ChallengeTab.hifz => l10n.challengesHifz,
  ChallengeTab.adhkar => l10n.challengesAdhkar,
  ChallengeTab.siyam => l10n.challengesSiyam,
};

/// Ouvre le mushaf au début de la sourate du défi. La lecture est comptée
/// dans les statistiques sans déplacer la position du wird.
Future<void> openChallenge(BuildContext context, ChallengeId id) async {
  if (id.qadr) {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const LaylatQadrScreen()));
    return;
  }
  if (id.firstTen) {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const DhulHijjaScreen()));
    return;
  }
  if (id.monthTasbih) {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const SacredTasbihScreen()));
    return;
  }
  if (id.dhikr) {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => id == ChallengeId.kursi
            ? const KursiChallengeScreen()
            : const SalawatChallengeScreen(),
      ),
    );
    return;
  }
  if (id.ramadan) {
    final period = currentRamadan();
    if (ramadanWird.needsQuestion(period)) {
      await showRamadanSetup(context);
      return;
    }
    if (ramadanWird.active(period)) {
      await openRamadanWird(context);
      return;
    }
    // Wird de Ramadan refusé : la khatma se lit dans l'onglet Wird.
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(appBar: AppBar(), body: const WirdTab()),
      ),
    );
    return;
  }
  if (id.fasting || id.ongoing) {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(),
          body: id.hifz
              ? const HifzTab()
              : id.adhkar
              ? const AdhkarTab()
              : const SiyamTab(),
        ),
      ),
    );
    return;
  }
  final riwaya = appSettings.riwaya;
  final text = await quranRepository.load(riwaya);
  if (!context.mounted) return;
  final sura = text.suras[id.sura! - 1];
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => wirdStore.versePerVerse
          ? VerseReaderScreen(riwaya: riwaya, challenge: id)
          : MushafReaderScreen(
              riwaya: riwaya,
              mode: ReaderMode.challenge,
              challenge: id,
              initialVerseIndex: text.indexOf(
                sura.number,
                sura.verses.first.number,
              ),
            ),
    ),
  );
}

/// Ouvre un défi tasbih créé dans la console.
Future<void> openCustomChallenge(BuildContext context, CustomChallenge c) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => CustomTasbihScreen(challenge: c)),
    );

/// Carte d'un défi de la console sur l'Accueil, comme celles des défis de
/// l'app : titre, total compté, bouton.
class CustomChallengeCard extends StatelessWidget {
  const CustomChallengeCard({
    super.key,
    required this.challenge,
    required this.width,
  });

  final CustomChallenge challenge;
  final double width;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final colors = challengeColors(ChallengeId.sacredTasbih);
    return SizedBox(
      width: width,
      child: Material(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
            ),
          ),
          child: InkWell(
            onTap: () => openCustomChallenge(context, challenge),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: ChallengeArtPainter(
                      ChallengeArt.moon,
                      rtl: Directionality.of(context) == TextDirection.rtl,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        CustomChallenge.pick(challenge.title, lang),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: _ink,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${dhikrChallengeStore.monthTasbihTotal(challenge.period)}',
                              style: const TextStyle(color: _ink),
                            ),
                          ),
                          Text(
                            l10n.challengeGo,
                            style: const TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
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

void openAllChallenges(BuildContext context, {ChallengeTab? tab}) {
  Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => ChallengesScreen(tab: tab)));
}

/// Avancement d'un défi en cours (null s'il n'est pas en cours, ou si le
/// texte n'est pas encore chargé pour un défi de lecture).
ChallengeProgress? challengeProgressNow(
  ChallengeId id,
  DateTime now,
  QuranText? text,
) {
  if (id.hifz) return hifzChallengeProgress(id, hifzStore);
  if (id.adhkar) return adhkarChallengeProgress(adhkarStore);
  if (id.dhikr) {
    if (challengeDays(id, now) == null) return null;
    return dhikrChallengeProgress(id, dhikrChallengeStore, now);
  }
  if (id.fasting) {
    if (!fastingChallengeOpen(id, now, appSettings.hijriAdjust)) return null;
    return fastingChallengeProgress(
      id,
      siyamStore,
      now,
      appSettings.hijriAdjust,
    );
  }
  if (id.qadr) {
    final night = qadrNight(now, appSettings.hijriAdjust);
    return night == null ? null : qadrStore.progress(night);
  }
  if (id.monthTasbih) {
    final adj = appSettings.hijriAdjust;
    if (!monthTasbihOpen(now, adj)) return null;
    // Tasbih ouvert : pas de nombre cible, seulement le total du mois.
    return ChallengeProgress(
      dhikrChallengeStore.monthTasbihTotal(monthTasbihPeriod(now, adj)),
      0,
    );
  }
  if (id.firstTen) {
    final dates = dhulHijjaDates(adhkarDay(now), appSettings.hijriAdjust);
    return dates == null ? null : dhulHijjaProgress(adhkarStore, dates);
  }
  if (id.ramadan) {
    final days = ramadanDays(now, appSettings.hijriAdjust);
    if (days == null || text == null) return null;
    if (ramadanWird.active(ramadanPeriod(now, appSettings.hijriAdjust))) {
      return ChallengeProgress(
        ramadanWird.versesRead(text),
        ramadanWird.goal * text.verseCount,
      );
    }
    return ramadanKhatmaProgress(wirdStore, appSettings.riwaya, text, days);
  }
  final days = challengeDays(id, now);
  if (days == null || text == null || id.sura == null) return null;
  return challengeProgress(id, wirdStore, appSettings.riwaya, text, days);
}

String progressLabel(
  AppLocalizations l10n,
  ChallengeId id,
  ChallengeProgress p,
) => id.monthTasbih
    ? '${p.read}'
    : id.fasting
    ? l10n.challengeFastDays(p.read, p.total)
    : id == ChallengeId.hifzDay
    ? l10n.challengePages(p.read, p.total)
    : id.adhkar || id.firstTen
    ? l10n.challengeFastDays(p.read, p.total)
    : id.qadr
    ? l10n.qadrNightsDone(p.read, p.total)
    : id.ramadan && ramadanWird.goal > 0 && ramadanWird.active(currentRamadan())
    ? l10n.ramadanKhatmaCount(
        roundedKhatmas(p.ratio * ramadanWird.goal),
        ramadanWird.goal,
      )
    : id == ChallengeId.kursi
    ? l10n.challengePrayers(p.read, p.total)
    : id == ChallengeId.salawat
    ? '${p.read} / ${p.total}'
    : l10n.challengeVerses(p.read, p.total);

/// Charge le texte de la riwaya choisie et reconstruit à chaque lecture.
class _WithText extends StatelessWidget {
  const _WithText({required this.builder});

  final Widget Function(BuildContext context, QuranText? text) builder;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        appSettings,
        wirdStore,
        siyamStore,
        hifzStore,
        adhkarStore,
        ramadanWird,
        qadrStore,
        dhikrChallengeStore,
        challengeControl,
      ]),
      builder: (context, _) => FutureBuilder<QuranText>(
        future: quranRepository.load(appSettings.riwaya),
        builder: (context, snap) => builder(context, snap.data),
      ),
    );
  }
}

/// Défis du moment sur l'Accueil, puis lien vers « Tous les défis ».
class HomeChallenges extends StatelessWidget {
  const HomeChallenges({super.key, required this.now});

  final DateTime now;

  /// La question du wird de Ramadan est proposée une fois par lancement.
  static bool _askedRamadan = false;

  void _askRamadan(BuildContext context) {
    if (_askedRamadan) return;
    final period = ramadanPeriod(now, appSettings.hijriAdjust);
    if (period == null || !ramadanWird.needsQuestion(period)) return;
    _askedRamadan = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) showRamadanSetup(context);
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: challengeControl,
    builder: (context, _) => _build(context),
  );

  Widget _build(BuildContext context) {
    _askRamadan(context);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final custom = challengeControl.openCustom(now);
    final current = currentChallenges(
      now,
      hijriAdjust: appSettings.hijriAdjust,
      withHifz: hifzStore.isSetUp(appSettings.riwaya),
      withAdhkar: adhkarStore.started,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                current.isEmpty && custom.isEmpty
                    ? l10n.challengesTitle
                    : l10n.challengesNow,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            TextButton(
              onPressed: () => openAllChallenges(context),
              child: Text(l10n.challengesAll),
            ),
          ],
        ),
        if (current.isNotEmpty || custom.isNotEmpty)
          _WithText(
            builder: (context, text) {
              // Défis terminés à la fin du slider.
              final sorted = doneLast(
                current,
                (id) => challengeProgressNow(id, now, text)?.done ?? false,
              );
              final count = sorted.length + custom.length;
              final width = count == 1
                  ? MediaQuery.sizeOf(context).width - 32
                  : 260.0;
              return SizedBox(
                height: 150,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: count,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  // Défis de la console d'abord : ce sont des annonces.
                  itemBuilder: (context, i) => i < custom.length
                      ? CustomChallengeCard(challenge: custom[i], width: width)
                      : _ChallengeCard(
                          id: sorted[i - custom.length],
                          now: now,
                          width: width,
                        ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Texte blanc sur le fond foncé des cartes de défi.
const _ink = Colors.white;

/// Garde l'ordre, avec les défis terminés à la fin.
List<ChallengeId> doneLast(
  List<ChallengeId> ids,
  bool Function(ChallengeId id) done,
) => [
  for (final id in ids)
    if (!done(id)) id,
  for (final id in ids)
    if (done(id)) id,
];

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.id,
    required this.now,
    required this.width,
  });

  final ChallengeId id;
  final DateTime now;
  final double width;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return _WithText(
      builder: (context, text) {
        final progress = challengeProgressNow(id, now, text);
        final done = progress?.done ?? false;
        final colors = challengeColors(id);
        return SizedBox(
          width: width,
          child: Material(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: done
                  ? const BorderSide(color: challengeDoneGreen, width: 2)
                  : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: done
                      ? [
                          Color.lerp(colors[0], challengeDoneGreen, 0.22)!,
                          Color.lerp(colors[1], challengeDoneGreen, 0.12)!,
                        ]
                      : colors,
                ),
              ),
              child: InkWell(
                onTap: () => openChallenge(context, id),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: ChallengeArtPainter(
                          challengeArt(id),
                          rtl: Directionality.of(context) == TextDirection.rtl,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            challengeName(l10n, id),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: _ink,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            challengeWhen(l10n, id),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: _ink.withValues(alpha: 0.75),
                            ),
                          ),
                          const Spacer(),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              minHeight: 6,
                              value: progress?.ratio ?? 0,
                              color: done ? challengeDoneGreen : Colors.white,
                              backgroundColor: Colors.white30,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  progress == null
                                      ? ''
                                      : progress.done
                                      ? l10n.challengeComplete
                                      : progressLabel(l10n, id, progress),
                                  style: const TextStyle(color: _ink),
                                ),
                              ),
                              if (done)
                                const Icon(
                                  Icons.check_circle,
                                  color: challengeDoneGreen,
                                )
                              else
                                Text(
                                  id.sura != null || id.ramadan
                                      ? l10n.challengeRead
                                      : l10n.challengeGo,
                                  style: const TextStyle(
                                    color: _ink,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Lien « Voir les défis » en bas des onglets Wird, Hifz, Adhkar, Siyam.
class ChallengesLink extends StatelessWidget {
  const ChallengesLink({super.key, required this.tab});

  final ChallengeTab tab;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CompactBanner(
      icon: Icons.emoji_events_outlined,
      color: SectionColors.challenges,
      title: l10n.challengesOfTab,
      onTap: () => openAllChallenges(context, tab: tab),
    );
  }
}

/// Tous les défis, groupés par onglet (ou ceux d'un seul onglet).
class ChallengesScreen extends StatelessWidget {
  const ChallengesScreen({super.key, this.tab});

  final ChallengeTab? tab;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final now = DateTime.now();
    final tabs = tab == null ? ChallengeTab.values : [tab!];
    return Scaffold(
      appBar: AppBar(
        title: Text(tab == null ? l10n.challengesAll : tabTitle(l10n, tab!)),
      ),
      body: _WithText(
        builder: (context, text) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final t in tabs) ...[
              if (tab == null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                  child: Text(
                    tabTitle(l10n, t),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              if (t == ChallengeTab.adhkar)
                for (final c in challengeControl.data.custom)
                  if (c.enabled && !DateUtils.dateOnly(now).isAfter(c.to))
                    _customTile(context, c),
              for (final id in ChallengeId.values)
                if (id.tab == t) _tile(context, l10n, id, now, text),
            ],
          ],
        ),
      ),
    );
  }

  Widget _customTile(BuildContext context, CustomChallenge c) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final open = c.isOpen(DateTime.now());
    return Card(
      child: ListTile(
        leading: const Icon(Icons.emoji_events, color: ImtidadColors.gold),
        title: Text(CustomChallenge.pick(c.title, lang)),
        subtitle: Text(
          open
              ? '${dhikrChallengeStore.monthTasbihTotal(c.period)}'
              : l10n.challengeNotNow,
        ),
        onTap: () => openCustomChallenge(context, c),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    AppLocalizations l10n,
    ChallengeId id,
    DateTime now,
    QuranText? text,
  ) {
    final open = challengeOpen(id, now, appSettings.hijriAdjust);
    final p = challengeProgressNow(id, now, text);
    String status;
    Widget? trailing;
    if (!id.active) {
      status = l10n.challengeSoon;
    } else if (!open) {
      status = l10n.challengeNotNow;
    } else if (p == null) {
      status = '';
    } else {
      status = p.done ? l10n.challengeComplete : progressLabel(l10n, id, p);
      trailing = p.done
          ? const Icon(Icons.check_circle, color: ImtidadColors.gold)
          : id.monthTasbih
          ? null
          : SizedBox(width: 48, child: LinearProgressIndicator(value: p.ratio));
    }
    return Card(
      child: ListTile(
        enabled: id.active,
        leading: Icon(
          id.active ? Icons.emoji_events : Icons.emoji_events_outlined,
          color: id.active ? ImtidadColors.gold : null,
        ),
        title: Text(challengeName(l10n, id)),
        subtitle: Text('${challengeWhen(l10n, id)} · $status'),
        trailing: trailing,
        onTap: id.active ? () => openChallenge(context, id) : null,
      ),
    );
  }
}
