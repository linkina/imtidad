import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../account/account_screen.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../prayer/prayer_notifications.dart';
import '../audio/tasmi3_screen.dart';
import '../contact/contact_screen.dart';
import '../groups/groups_screen.dart' show openGroups;
import '../hifz/hifz_tab.dart' show openHifzMode;
import '../more/sections_screen.dart';
import '../more/settings_screen.dart';
import '../prayer/prayer_settings_screen.dart';
import '../quran/quran_repository.dart';
import '../shell/sections.dart';
import '../widget/widgets_screen.dart';
import 'guide_art.dart';

/// Une étape d'une fiche : un titre, une ou deux phrases, un dessin.
class GuideStep {
  const GuideStep(this.title, this.body, this.art, {this.androidOnly = false});

  final String title;
  final String body;
  final Widget art;

  /// Fonction absente du site web : l'étape porte la mention « app Android ».
  final bool androidOnly;
}

/// Les fiches du guide, dans l'ordre d'affichage. Les libellés des boutons
/// cités viennent des mêmes textes que les écrans : ils ne peuvent pas s'en
/// écarter.
enum GuideTopic {
  start(Icons.flag, SectionColors.streak),
  sections(Icons.tune, SectionColors.wird),
  quran(Icons.auto_stories, SectionColors.coran),
  wird(Icons.menu_book, SectionColors.wird),
  hifz(Icons.psychology, SectionColors.hifz),
  tasmi3(Icons.mic, Color(0xFFEC4899)),
  adhkar(Icons.radio_button_checked, SectionColors.adhkar),
  siyam(Icons.nightlight, SectionColors.siyam),
  circles(Icons.groups, SectionColors.groups),
  prayers(Icons.notifications, SectionColors.qibla),
  widgets(Icons.widgets, SectionColors.prayers),
  account(Icons.settings, Color(0xFF64748B)),
  contact(Icons.mail, SectionColors.coran);

  const GuideTopic(this.icon, this.color);

  final IconData icon;
  final Color color;

  String title(AppLocalizations l) => switch (this) {
    start => l.guideStartTitle,
    sections => l.mySections,
    quran => l.fullQuran,
    wird => l.tabWird,
    hifz => l.tabHifz,
    tasmi3 => l.hifzTasmi3Card,
    adhkar => l.tabAdhkar,
    siyam => l.guideSiyamTitle,
    circles => l.groupsTitle,
    prayers => l.guidePrayerTitle,
    widgets => l.widgetsTitle,
    account => l.guideAccountTitle,
    contact => l.contactTitle,
  };

  String subtitle(AppLocalizations l) => switch (this) {
    start => l.guideStartSub,
    sections => l.guideSectionsSub,
    quran => l.guideQuranSub,
    wird => l.guideWirdSub,
    hifz => l.guideHifzSub,
    tasmi3 => l.guideTasmiSub,
    adhkar => l.guideAdhkarSub,
    siyam => l.guideSiyamSub,
    circles => l.guideCirclesSub,
    prayers => l.guidePrayerSub,
    widgets => l.guideWidgetsSub,
    account => l.guideAccountSub,
    contact => l.guideContactSub,
  };

  /// Ouvre la vraie page dont parle la fiche (bouton « Essayer »).
  Future<void> open(BuildContext context) async {
    Future<void> push(Widget page) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => page));
    switch (this) {
      case start:
        await push(const SettingsScreen());
      case sections:
        await push(const SectionsScreen());
      case quran:
        await openSectionPage(context, AppSection.quran);
      case wird:
        await openSectionPage(context, AppSection.wird);
      case hifz:
        await openSectionPage(context, AppSection.hifz);
      case tasmi3:
        final riwaya = appSettings.riwaya;
        final text = await quranRepository.load(riwaya);
        if (context.mounted) {
          await openHifzMode(context, riwaya, text, tasmi3: true);
        }
      case adhkar:
        await openSectionPage(context, AppSection.adhkar);
      case siyam:
        await openSectionPage(context, AppSection.siyam);
      case circles:
        await openGroups(context);
      case prayers:
        await push(const PrayerSettingsScreen());
      case widgets:
        await push(const WidgetsScreen());
      case account:
        await push(const AccountScreen());
      case contact:
        await push(const ContactScreen());
    }
  }

  List<GuideStep> steps(AppLocalizations l) => switch (this) {
    start => [
      GuideStep(
        l.guideStart1Title,
        l.guideStart1Body(l.more, l.settings),
        ArtChips([l.riwayaHafs, l.riwayaWarsh], color: color),
      ),
      GuideStep(
        l.guideStart3Title,
        l.guideStart3Body(l.quickAccess),
        ArtTiles([
          (Icons.track_changes, l.quickWird, SectionColors.wird),
          (Icons.bookmark, l.bookmarks, SectionColors.bookmarks),
          (Icons.explore_outlined, l.qibla, SectionColors.qibla),
          (Icons.touch_app_outlined, l.tasbihTitle, SectionColors.adhkar),
        ]),
      ),
      GuideStep(
        l.guideStart4Title,
        l.guideStart4Body(l.more, l.myProgress),
        ArtProgress(
          color: SectionColors.wird,
          icon: Icons.eco,
          label: l.levelTitle(3, l.levelName('3')),
          value: 0.6,
        ),
      ),
    ],
    sections => [
      GuideStep(
        l.guideSections1Title,
        l.guideSections1Body,
        ArtNavBar([
          (Icons.home, l.tabHome, SectionColors.wird),
          for (final s in AppSection.values)
            (
              sectionIcon(s, selected: true),
              sectionLabel(l, s),
              sectionColor(s),
            ),
          (Icons.menu, l.more, SectionColors.wird),
        ], selected: 2),
      ),
      GuideStep(
        l.guideSections2Title,
        l.guideSections2Body(l.more, l.settings, l.mySections),
        ArtSwitches([
          for (final s in AppSection.values)
            (
              sectionIcon(s, selected: true),
              sectionLabel(l, s),
              sectionColor(s),
              s != AppSection.siyam,
            ),
        ]),
      ),
      GuideStep(
        l.guideSections3Title,
        l.guideSections3Body(l.more, l.otherSections),
        ArtRows(
          [
            (
              sectionIcon(AppSection.siyam, selected: true),
              sectionLabel(l, AppSection.siyam),
            ),
          ],
          color: sectionColor(AppSection.siyam),
          tapped: 0,
        ),
      ),
      GuideStep(
        l.guideSections4Title,
        l.guideSections4Body(l.more, l.notificationsTitle),
        ArtSwitches([
          (Icons.nightlight, l.siyamReminders, SectionColors.siyam, true),
        ]),
      ),
    ],
    quran => [
      GuideStep(
        l.guideQuran1Title,
        l.guideQuran1Body(l.fullQuran, l.readerModeWird, l.readerModeFree),
        ArtPage(color: color, arrows: true),
      ),
      GuideStep(
        l.guideQuran2Title,
        l.guideQuran2Body(l.goTo, l.search, l.bookmarks),
        ArtTiles([
          (Icons.menu_book, l.goTo, color),
          (Icons.search, l.search, color),
          (Icons.bookmarks_outlined, l.bookmarks, color),
        ]),
      ),
      GuideStep(
        l.guideQuran3Title,
        l.guideQuran3Body(l.audioTitle),
        ArtPage(
          color: color,
          below: ArtRows(
            [(Icons.headphones, l.audioTitle)],
            color: SectionColors.wird,
            tapped: 0,
          ),
        ),
      ),
      GuideStep(
        l.guideQuran4Title,
        l.guideQuran4Body(l.more, l.likedVerses),
        ArtColumn([
          ArtPage(color: color, verse: true),
          ArtRows([
            (Icons.headphones, l.readerListenFromHere),
            (Icons.bookmark_add, l.bookmarkAdd),
            (Icons.favorite_border, l.like),
          ], color: color),
        ]),
      ),
      GuideStep(
        l.guideQuran6Title,
        l.guideQuran6Body(l.tafsirTitle, l.nuzulTitle),
        ArtRows(
          [
            (Icons.menu_book_outlined, l.tafsirTitle),
            (Icons.history_edu, l.nuzulTitle),
          ],
          color: color,
          tapped: 0,
        ),
      ),
      GuideStep(
        l.guideQuran7Title,
        l.guideQuran7Body(l.display),
        ArtColumn([
          ArtPage(color: color, verse: true),
          ArtRows([(Icons.compare_arrows, l.similarTitle(2))], color: color),
        ]),
      ),
      GuideStep(
        l.guideQuran5Title,
        l.guideQuran5Body(l.display, l.displayVerse),
        ArtTiles([
          (Icons.text_fields, l.textSize, color),
          (Icons.dark_mode_outlined, l.nightMode, color),
          (Icons.view_carousel_outlined, l.displayVerse, color),
        ]),
      ),
    ],
    wird => [
      GuideStep(
        l.guideWird1Title,
        l.guideWird1Body(l.wirdChangeGoal, l.wirdChangeStart),
        ArtChips([
          l.unitPages,
          l.unitHizb,
          l.unitJuz,
          l.unitVerses,
        ], color: color),
      ),
      GuideStep(
        l.guideWird2Title,
        l.guideWird2Body(l.wirdContinue, l.readUpToHere, l.imDone),
        ArtHero(
          color: color,
          title: l.wirdTodayTitle,
          button: l.wirdContinue,
          ratio: 0.6,
        ),
      ),
      GuideStep(
        l.guideWird3Title,
        l.guideWird3Body(l.wirdManual),
        ArtRows([(Icons.edit_note, l.wirdManual)], color: color, tapped: 0),
      ),
      GuideStep(l.guideWird4Title, l.guideWird4Body, const ArtStreak()),
    ],
    hifz => [
      GuideStep(
        l.guideHifz1Title,
        l.guideHifz1Body,
        ArtHero(
          color: color,
          title: l.hifzSetupTitle,
          button: l.hifzSetupStart,
        ),
      ),
      GuideStep(
        l.guideHifz2Title,
        l.guideHifz2Body,
        ArtRows([
          (Icons.add_circle_outline, l.hifzSabaq),
          (Icons.history, l.hifzSabqi),
          (Icons.auto_stories_outlined, l.hifzManzil),
        ], color: color),
      ),
      GuideStep(
        l.guideHifz3Title,
        l.guideHifz3Body(l.hifzLearn, l.tafsirTitle),
        ArtWords(
          const [
            ArtWord.plain,
            ArtWord.plain,
            ArtWord.hidden,
            ArtWord.plain,
            ArtWord.hidden,
            ArtWord.plain,
            ArtWord.hidden,
            ArtWord.hidden,
          ],
          color: color,
          icon: Icons.headphones,
        ),
      ),
      GuideStep(
        l.guideHifz4Title,
        l.guideHifz4Body(l.hifzAgain),
        ArtChips([l.hifzGood, l.hifzHesitant, l.hifzAgain], color: color),
      ),
      GuideStep(
        l.guideHifz5Title,
        l.guideHifz5Body(l.hifzQuiz, l.hifzErrors),
        ArtRows([
          (Icons.quiz_outlined, l.hifzQuiz),
          (Icons.error_outline, l.hifzErrors),
        ], color: color),
      ),
      GuideStep(
        l.guideHifz7Title,
        l.guideHifz7Body(l.lastRecView),
        ArtColumn([
          ArtRows(
            [(Icons.menu_book_outlined, l.lastRecView)],
            color: color,
            tapped: 0,
          ),
          ArtChips(
            [l.hifzMistakesAlone, l.hifzMistakesAround, l.hifzMistakesPage],
            color: color,
            selected: 1,
          ),
        ]),
      ),
      GuideStep(
        l.guideHifz6Title,
        l.guideHifz6Body(l.hifzManualLearned, l.hifzManualReviewed),
        ArtRows([
          (Icons.add, l.hifzManualLearned),
          (Icons.history, l.hifzManualReviewed),
        ], color: color),
      ),
    ],
    tasmi3 => [
      GuideStep(
        l.guideTasmi1Title,
        l.guideTasmi1Body,
        ArtRows([
          (Icons.today_outlined, l.hifzTodayReview),
          (Icons.edit_note, l.hifzChooseOther),
        ], color: color),
      ),
      GuideStep(
        l.guideTasmi2Title,
        l.guideTasmi2Body,
        ArtWords(
          const [
            ArtWord.ok,
            ArtWord.ok,
            ArtWord.ok,
            ArtWord.hidden,
            ArtWord.hidden,
            ArtWord.hidden,
          ],
          color: color,
          mic: true,
        ),
      ),
      GuideStep(
        l.guideTasmi3Title,
        l.guideTasmi3Body(Tasmi3Screen.faultPause.inSeconds),
        ArtWords(
          const [
            ArtWord.ok,
            ArtWord.ok,
            ArtWord.wrong,
            ArtWord.hidden,
            ArtWord.hidden,
          ],
          color: color,
          icon: Icons.vibration,
        ),
      ),
      GuideStep(
        l.guideTasmi4Title,
        l.guideTasmi4Body,
        ArtWords(const [
          ArtWord.ok,
          ArtWord.ok,
          ArtWord.wrong,
          ArtWord.ok,
          ArtWord.helped,
          ArtWord.ok,
          ArtWord.ok,
          ArtWord.ok,
        ], color: color),
      ),
      GuideStep(
        l.guideTasmi7Title,
        l.guideTasmi7Body(l.tasmi3AddedRemove),
        ArtRows([(Icons.event_repeat, l.tasmi3Added(18))], color: color),
      ),
      GuideStep(
        l.guideTasmi6Title,
        l.guideTasmi6Body(l.lastRecView),
        ArtRows([
          (Icons.play_arrow, l.hifzContinue),
          (Icons.menu_book_outlined, l.lastRecView),
          (Icons.replay, l.hifzRedoLast),
        ], color: color),
      ),
      GuideStep(
        l.guideTasmi5Title,
        l.guideTasmi5Body(l.tasmi3ModeRecord, l.tasmi3AiTitle),
        ArtRows([
          (Icons.fiber_manual_record, l.tasmi3ModeRecord),
          (Icons.auto_awesome, l.tasmi3AiTitle),
        ], color: color),
      ),
    ],
    adhkar => [
      GuideStep(
        l.guideAdhkar1Title,
        l.guideAdhkar1Body,
        ArtColumn([
          ArtChips([l.adhkarMorning, l.adhkarEvening], color: color),
          ArtCounter(color: color, count: 2, goal: 3),
        ]),
      ),
      GuideStep(
        l.guideAdhkar2Title,
        l.guideAdhkar2Body,
        ArtTiles([
          (Icons.star, l.adhkarFavorite, ImtidadColors.gold),
          (Icons.share_outlined, l.adhkarShare, color),
          (Icons.text_fields, l.adhkarDisplay, color),
        ]),
      ),
      GuideStep(
        l.guideAdhkar3Title,
        l.guideAdhkar3Body(l.myAdhkarTitle),
        ArtRows([(Icons.add, l.myAdhkarAdd)], color: color, tapped: 0),
      ),
      GuideStep(
        l.guideAdhkar4Title,
        l.guideAdhkar4Body,
        ArtCounter(color: color, count: 33, goal: 33, vibrates: true),
      ),
    ],
    siyam => [
      GuideStep(
        l.guideSiyam1Title,
        l.guideSiyam1Body(l.siyamFastedToday),
        ArtHero(
          color: color,
          title: l.siyamTodayKind(l.fastMondayThursday),
          button: l.siyamFastedToday,
          icon: Icons.check,
        ),
      ),
      GuideStep(
        l.guideSiyam2Title,
        l.guideSiyam2Body,
        ArtCalendar(
          color: color,
          done: l.siyamFasted,
          suggested: l.siyamSuggested,
        ),
      ),
      GuideStep(
        l.guideSiyam3Title,
        l.guideSiyam3Body,
        ArtStepper(color: color, label: l.siyamQadaTitle, value: 4),
      ),
      GuideStep(
        l.guideSiyam4Title,
        l.guideSiyam4Body(l.challengesOfTab),
        ArtRows([
          (Icons.auto_stories, l.challengeKahf),
          (Icons.psychology, l.challengeHifzWeek),
          (Icons.radio_button_checked, l.challengeAdhkarWeek),
        ], color: ImtidadColors.deepGold),
      ),
      GuideStep(
        l.guideSiyam5Title,
        l.guideSiyam5Body,
        ArtRows([
          (Icons.menu_book, l.ramadanWirdTitle),
          (Icons.nights_stay, l.challengeLaylatQadr),
        ], color: ImtidadColors.deepGold),
      ),
    ],
    circles => [
      GuideStep(
        l.guideCircles1Title,
        l.guideCircles1Body(l.groupsCreate, l.groupsJoin),
        ArtCode(color: color, label: l.groupsCode),
      ),
      GuideStep(
        l.guideCircles2Title,
        l.guideCircles2Body(l.groupsIReadToday),
        ArtColumn([
          ArtMembers(color: color, done: 3),
          ArtRows(
            [(Icons.check_circle_outline, l.groupsIReadToday)],
            color: color,
            tapped: 0,
          ),
        ]),
      ),
      GuideStep(
        l.guideCircles3Title,
        l.guideCircles3Body,
        ArtProgress(
          color: SectionColors.hifz,
          icon: Icons.psychology,
          label: l.circleHifzPlanTitle,
          value: 0.4,
        ),
      ),
      GuideStep(l.guideCircles4Title, l.guideCircles4Body, const ArtPodium()),
      GuideStep(
        l.guideCircles6Title,
        l.guideCircles6Body,
        ArtRows([(Icons.format_quote, l.circleWeekVerse)], color: color),
      ),
      GuideStep(
        l.guideCircles7Title,
        l.guideCircles7Body(l.circleRecap),
        ArtColumn([
          ArtTiles([
            (Icons.auto_stories, l.circleBadgeKhatma(1), SectionColors.wird),
            (Icons.calendar_month, l.circleBadgeWeek(1), color),
            (Icons.quiz, l.circleBadgeQuiz(10), ImtidadColors.gold),
          ]),
          ArtRows(
            [(Icons.summarize_outlined, l.circleRecap)],
            color: color,
            tapped: 0,
          ),
        ]),
      ),
      GuideStep(
        l.guideCircles5Title,
        l.guideCircles5Body,
        ArtRows([
          (Icons.badge_outlined, l.groupsChangeMyName),
          (Icons.logout, l.groupsLeave),
        ], color: color),
      ),
    ],
    prayers => [
      GuideStep(
        l.guidePrayer1Title,
        l.guidePrayer1Body(l.settings, l.prayerSettings),
        ArtRows([
          (Icons.location_on_outlined, l.chooseCity),
          (Icons.mosque_outlined, l.nextPrayer),
        ], color: color),
      ),
      GuideStep(
        l.guidePrayer2Title,
        l.guidePrayer2Body(l.more, l.notificationsTitle),
        ArtChips([
          if (!PrayerNotifications.isIphone) l.soundAdhan,
          l.soundAdhanShort,
          l.soundBip,
          l.soundSilent,
        ], color: color),
        androidOnly: true,
      ),
      GuideStep(
        l.guidePrayer3Title,
        l.guidePrayer3Body(l.notificationsCalm),
        ArtRows([
          (Icons.menu_book, l.wirdReminder),
          (Icons.psychology, l.hifzReminder),
          (Icons.nightlight, l.siyamReminders),
        ], color: color),
        androidOnly: true,
      ),
      GuideStep(
        l.guidePrayer4Title,
        l.guidePrayer4Body(l.qibla),
        ArtCompass(label: l.qiblaAligned),
      ),
      GuideStep(
        l.guidePrayer7Title,
        l.guidePrayer7Body(l.eidShare),
        ArtRows([
          (Icons.nightlight, l.eidFitrTitle),
          (Icons.celebration, l.eidAdhaTitle),
        ], color: color),
      ),
      if (!PrayerNotifications.isIphone)
        GuideStep(
          l.guidePrayer6Title,
          l.guidePrayer6Body(l.notifCheckTitle),
          ArtRows([
            (Icons.check_circle, l.notifCheckAllowed),
            (Icons.check_circle, l.notifCheckExact),
            (Icons.error, l.notifCheckBattery),
          ], color: color),
          androidOnly: true,
        ),
    ],
    widgets => [
      GuideStep(
        l.guideWidgets1Title,
        l.guideWidgets1Body(l.more, l.settings, l.widgetsTitle, l.widgetAdd),
        ArtRows(
          [(Icons.add_to_home_screen, l.widgetAdd)],
          color: color,
          tapped: 0,
        ),
        androidOnly: true,
      ),
      GuideStep(
        l.guideWidgets2Title,
        l.widgetAddManual,
        ArtTiles([
          (Icons.widgets_outlined, l.widgetsTitle, color),
          (Icons.menu_book, l.appTitle, SectionColors.wird),
        ]),
        androidOnly: true,
      ),
      GuideStep(
        l.guideWidgets3Title,
        l.guideWidgets3Body,
        ArtColumn([
          ArtTiles([
            (Icons.mosque_outlined, l.widgetSmallName, SectionColors.prayers),
            (Icons.menu_book, l.widgetMediumName, SectionColors.wird),
            (Icons.today, l.widgetLargeName, SectionColors.streak),
          ]),
          ArtTiles([
            (Icons.wb_sunny_outlined, l.widgetAdhkarName, SectionColors.adhkar),
            (
              Icons.touch_app_outlined,
              l.widgetTasbihName,
              SectionColors.adhkar,
            ),
            (Icons.checklist, l.widgetGoalsName, SectionColors.wird),
          ]),
        ]),
      ),
      GuideStep(
        l.guideWidgets4Title,
        l.guideWidgets4Body(l.widgetTasbihName, l.widgetGoalsName),
        ArtRows([
          (Icons.check_box, l.wirdTodayTitle),
          (Icons.check_box, l.adhkarMorning),
          (Icons.check_box_outline_blank, l.adhkarEvening),
        ], color: color),
        androidOnly: true,
      ),
      GuideStep(
        l.guideWidgets5Title,
        l.guideWidgets5Body(l.widgetLargeName),
        ArtSwitches([
          (Icons.calendar_month, l.widgetShowHijri, color, true),
          (Icons.mosque_outlined, l.widgetShowToday, color, true),
          (
            Icons.local_fire_department,
            l.widgetShowStreak,
            SectionColors.streak,
            false,
          ),
        ]),
      ),
    ],
    account => [
      GuideStep(
        l.guideAccount1Title,
        l.guideAccount1Body,
        ArtTiles([
          (Icons.verified_user, l.accountTitle, SectionColors.wird),
          (Icons.cloud_upload_outlined, l.backupNow, SectionColors.coran),
          (Icons.cloud_download_outlined, l.backupRestore, SectionColors.coran),
        ]),
      ),
      GuideStep(
        l.guideAccount2Title,
        l.guideAccount2Body(l.settings),
        ArtChips(
          [l.themeSystem, l.themeLight, l.themeDark],
          color: color,
          selected: 2,
        ),
      ),
      GuideStep(
        l.guideAccount4Title,
        l.guideAccount4Body(l.more, l.shareApp),
        ArtRows([(Icons.share_outlined, l.shareApp)], color: color, tapped: 0),
      ),
      GuideStep(
        l.guideAccount5Title,
        l.guideAccount5Body(l.more, l.rateApp),
        ArtRows([(Icons.star_outline, l.rateApp)], color: color, tapped: 0),
      ),
    ],
    contact => [
      GuideStep(
        l.guideContact1Title,
        l.guideContact1Body,
        ArtTiles([
          (Icons.lightbulb_outline, l.contactTopicSuggestion, color),
          (Icons.spellcheck, l.contactTopicContent, color),
          (Icons.bug_report_outlined, l.contactTopicBug, color),
        ]),
      ),
      GuideStep(
        l.guideContact2Title,
        l.guideContact2Body(l.more, l.contactTitle, l.contactSend),
        ArtRows(
          [
            (Icons.lightbulb_outline, l.contactTopicSuggestion),
            (Icons.edit_outlined, l.contactMessage),
            (Icons.send, l.contactSend),
          ],
          color: color,
          tapped: 2,
        ),
      ),
      GuideStep(
        l.guideContact3Title,
        l.guideContact3Body(l.reportAction),
        ArtColumn([
          ArtPage(color: color, verse: true),
          ArtRows(
            [(Icons.flag_outlined, l.reportAction)],
            color: color,
            tapped: 0,
          ),
        ]),
      ),
      GuideStep(
        l.guideContact4Title,
        l.guideContact4Body(l.contactTitle, l.contactMine),
        ArtRows([
          (Icons.mail_outline, l.contactMine),
          (Icons.reply, l.contactAnswer),
        ], color: color),
      ),
    ],
  };
}
