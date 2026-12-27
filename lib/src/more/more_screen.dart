import 'package:material_ui/material_ui.dart';

import '../app/usage_stats.dart';
import '../account/account_screen.dart';
import '../account/account_service.dart';
import '../contact/contact_screen.dart';
import '../contact/inbox.dart';
import '../contact/inbox_screen.dart';
import '../groups/groups_screen.dart';
import '../groups/groups_store.dart';
import '../groups/quiz/question_editor.dart';
import '../guide/guide_screen.dart';
import '../../l10n/gen/app_localizations.dart';
import '../app/app_review.dart';
import '../app/settings.dart';
import '../app/share.dart';
import '../firebase/review_sync.dart';
import '../quran/sura_list_screen.dart';
import '../reader/mushaf_reader_screen.dart';
import '../wird/wird_tab.dart';
import '../review/admin_screen.dart';
import '../review/review_progress.dart';
import '../onboarding/onboarding_screen.dart';
import '../progress/progress_screen.dart';
import '../reminders/notifications_screen.dart';
import '../shell/sections.dart';
import 'about_screen.dart';
import 'sections_screen.dart';
import 'settings_screen.dart';

/// Menu « Plus » : guide d'utilisation, partager l'app, noter l'app, mon avancement, Coran complet, réglages, signaler une
/// erreur, à propos et sources (et, pour l'admin, les messages reçus et
/// l'administration).
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, this.asSheet = false});

  /// Ouvert en panneau depuis la barre du bas : bouton Fermer.
  final bool asSheet;

  @override
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.more, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void open(Widget page) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => page));
    final sync = ReviewSync.instance;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.more),
        automaticallyImplyLeading: !asSheet,
        actions: [
          if (asSheet)
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => Navigator.of(context).pop(),
            ),
        ],
      ),
      body: ListView(
        children: [
          ListenableBuilder(
            listenable: account..start(),
            builder: (context, _) => ListTile(
              leading: Icon(
                account.isLinked ? Icons.verified_user : Icons.account_circle,
              ),
              title: Text(l10n.accountTitle),
              subtitle: Text(
                account.isLinked
                    ? (account.email ?? l10n.accountLinkedTitle)
                    : l10n.accountGuest,
              ),
              onTap: () => open(const AccountScreen()),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: Text(l10n.guideTitle),
            subtitle: Text(l10n.guideSub),
            onTap: () => open(const GuideScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.share_outlined),
            title: Text(l10n.shareApp),
            subtitle: Text(l10n.shareAppHelp),
            onTap: () => sendShare(context, l10n.shareAppText(appShareUrl)),
          ),
          if (appStoreUrl != null)
            ListTile(
              leading: const Icon(Icons.star_outline),
              title: Text(l10n.rateApp),
              subtitle: Text(l10n.rateAppHelp),
              onTap: appReview.openStore,
            ),
          // Sections sans onglet en bas : elles s'ouvrent d'ici (le Mushaf
          // n'est dans Plus que s'il n'a pas son onglet).
          ListenableBuilder(
            listenable: appSettings,
            builder: (context, _) {
              final hidden = [
                for (final s in AppSection.values)
                  if (!appSettings.shows(s)) s,
              ];
              if (hidden.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Text(
                      l10n.otherSections,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  for (final s in hidden)
                    ListTile(
                      leading: Icon(
                        sectionIcon(s, selected: true),
                        color: sectionColor(s),
                      ),
                      title: Text(sectionLabel(l10n, s)),
                      // Mushaf masqué en bas : même fenêtre que l'onglet
                      // (wird ou lecture libre).
                      onTap: () => s == AppSection.quran
                          ? openQuranReader(context)
                          : openSectionPage(context, s),
                    ),
                  ListTile(
                    leading: const Icon(Icons.tune),
                    title: Text(l10n.mySections),
                    onTap: () => open(const SectionsScreen()),
                  ),
                  const Divider(),
                ],
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.insights),
            title: Text(l10n.myProgress),
            onTap: () => open(const ProgressScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.groups),
            title: Text(l10n.groupsTitle),
            onTap: () => openGroups(context),
          ),
          ListTile(
            leading: const Icon(Icons.favorite_border),
            title: Text(l10n.likedVerses),
            onTap: () => openLikedVerses(context),
          ),
          // Partie testeur : seulement pour l'admin et les testeurs désignés.
          ListenableBuilder(
            listenable: reviewProgress,
            builder: (context, _) => reviewProgress.isTester
                ? ListTile(
                    leading: const Icon(Icons.fact_check_outlined),
                    title: Text(l10n.reviewSuras),
                    onTap: () =>
                        open(SuraListScreen(riwaya: appSettings.riwaya)),
                  )
                : const SizedBox.shrink(),
          ),
          ListTile(
            leading: const Icon(Icons.slideshow_outlined),
            title: Text(l10n.onbReplay),
            onTap: () => open(const OnboardingScreen(replay: true)),
          ),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: Text(l10n.notificationsTitle),
            onTap: () => open(const NotificationsScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.settings),
            title: Text(l10n.settings),
            onTap: () => open(const SettingsScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.flag_outlined),
            title: Text(l10n.reportError),
            subtitle: Text(l10n.reportErrorText),
          ),
          ListTile(
            leading: ListenableBuilder(
              listenable: contactInbox,
              builder: (context, _) => Badge(
                isLabelVisible: contactInbox.unreadReplies > 0,
                label: Text('${contactInbox.unreadReplies}'),
                child: const Icon(Icons.mail_outline),
              ),
            ),
            title: Text(l10n.contactTitle),
            onTap: () => open(const ContactScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.aboutSources),
            onTap: () => open(const AboutScreen()),
          ),
          // Admin : messages reçus (avec le nombre à traiter) et
          // administration.
          ListenableBuilder(
            listenable: contactInbox,
            builder: (context, _) => !contactInbox.isAdmin
                ? const SizedBox.shrink()
                : Column(
                    children: [
                      ListTile(
                        leading: Badge(
                          isLabelVisible: contactInbox.unread > 0,
                          label: Text('${contactInbox.unread}'),
                          child: const Icon(Icons.inbox_outlined),
                        ),
                        title: Text(l10n.inboxTitle),
                        onTap: () => open(const InboxScreen()),
                      ),
                      ListTile(
                        leading: const Icon(Icons.admin_panel_settings),
                        title: Text(l10n.adminTitle),
                        onTap: () => open(const AdminScreen()),
                      ),
                    ],
                  ),
          ),
          // Banque de questions des quiz : admin et testeurs.
          if (sync != null)
            ListenableBuilder(
              listenable: reviewProgress,
              builder: (context, _) => reviewProgress.isTester
                  ? ListTile(
                      leading: const Icon(Icons.quiz_outlined),
                      title: Text(l10n.quizBankTitle),
                      onTap: () async {
                        final backend = await groupsStore.connect();
                        final admin = await sync.isAdmin();
                        if (backend == null || !context.mounted) return;
                        open(
                          QuestionBankScreen(
                            backend: backend,
                            isAdmin: admin,
                            authorName: reviewProgress.testerName ?? '',
                          ),
                        );
                      },
                    )
                  : const SizedBox.shrink(),
            ),
          if (sync != null)
            ListenableBuilder(
              listenable: reviewProgress,
              builder: (context, _) => reviewProgress.isTester
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: SelectableText(
                        l10n.testerId(sync.uid),
                        style: Theme.of(context).textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }
}
