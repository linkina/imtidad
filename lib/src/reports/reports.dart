import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../firebase/firebase_boot.dart';

/// Ce qu'on signale.
enum ReportKind { verse, dhikr, member, quiz }

/// Raisons proposées, selon ce qu'on signale.
enum ReportReason {
  // Verset
  verseText,
  verseSplit,
  verseDisplay,
  verseAudio,
  // Dhikr
  dhikrArabic,
  dhikrTranslation,
  dhikrTranslit,
  dhikrSource,
  // Membre d'un cercle
  memberName,
  memberBehavior,
  memberParts,
  // Question de quiz
  quizWrong,
  quizUnclear,
  // Partout
  other;

  static List<ReportReason> forKind(ReportKind k) => switch (k) {
    ReportKind.verse => [
      verseText,
      verseSplit,
      verseDisplay,
      verseAudio,
      other,
    ],
    ReportKind.dhikr => [
      dhikrArabic,
      dhikrTranslation,
      dhikrTranslit,
      dhikrSource,
      other,
    ],
    ReportKind.member => [memberName, memberBehavior, memberParts, other],
    ReportKind.quiz => [quizWrong, quizUnclear, other],
  };

  String label(AppLocalizations l10n) => switch (this) {
    verseText => l10n.reportVerseText,
    verseSplit => l10n.reportVerseSplit,
    verseDisplay => l10n.reportVerseDisplay,
    verseAudio => l10n.reportVerseAudio,
    dhikrArabic => l10n.reportDhikrArabic,
    dhikrTranslation => l10n.reportDhikrTranslation,
    dhikrTranslit => l10n.reportDhikrTranslit,
    dhikrSource => l10n.reportDhikrSource,
    memberName => l10n.reportMemberName,
    memberBehavior => l10n.reportMemberBehavior,
    memberParts => l10n.reportMemberParts,
    quizWrong => l10n.reportQuizWrong,
    quizUnclear => l10n.reportQuizUnclear,
    other => l10n.reportOther,
  };
}

/// Un signalement, envoyé dans Firestore (`reports`) et lu par l'admin.
class Report {
  const Report({
    required this.kind,
    required this.target,
    required this.reason,
    required this.details,
    this.riwaya,
    this.extra = const {},
  });

  final ReportKind kind;

  /// Verset « 2:255 », dhikr « me:3 », membre « groupe/uid ».
  final String target;
  final ReportReason reason;
  final String details;
  final String? riwaya;

  /// Contexte utile à la relecture (nom du membre, du cercle…).
  final Map<String, String> extra;

  static const maxDetails = 500;

  Map<String, Object?> toMap(String uid) => {
    'kind': kind.name,
    'target': target,
    'reason': reason.name,
    'details': details,
    'riwaya': ?riwaya,
    'extra': extra,
    'reporterUid': uid,
    'status': 'new',
    'createdAt': FieldValue.serverTimestamp(),
  };
}

/// Envoi et lecture des signalements.
abstract final class Reports {
  /// Remplacé dans les tests.
  static Future<bool> Function(Report r) send = _send;

  static Future<bool> _send(Report r) async {
    if (!await FirebaseBoot.ensure()) return false;
    try {
      await FirebaseFirestore.instance
          .collection('reports')
          .add(r.toMap(FirebaseAuth.instance.currentUser!.uid))
          .timeout(const Duration(seconds: 15));
      return true;
    } catch (e) {
      debugPrint('Signalement non envoyé : $e');
      return false;
    }
  }

  /// Pour l'admin : les plus récents d'abord.
  static Future<List<Map<String, dynamic>>> latest({int limit = 200}) async {
    final snap = await FirebaseFirestore.instance
        .collection('reports')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return [
      for (final d in snap.docs) {...d.data(), 'id': d.id},
    ];
  }

  static Future<void> setStatus(String id, String status) => FirebaseFirestore
      .instance
      .collection('reports')
      .doc(id)
      .update({'status': status});
}

/// Bouton drapeau : ouvre l'encadré du signalement.
class ReportButton extends StatelessWidget {
  const ReportButton({
    super.key,
    required this.kind,
    required this.target,
    required this.title,
    this.riwaya,
    this.extra = const {},
    this.color,
    this.onSent,
  });

  final ReportKind kind;
  final String target;
  final String title;
  final String? riwaya;
  final Map<String, String> extra;
  final Color? color;

  /// Appelé une fois le signalement envoyé.
  final VoidCallback? onSent;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: AppLocalizations.of(context).reportAction,
    icon: Icon(Icons.flag_outlined, color: color),
    onPressed: () => showReportDialog(
      context,
      kind: kind,
      target: target,
      title: title,
      riwaya: riwaya,
      extra: extra,
      onSent: onSent,
    ),
  );
}

/// Encadré du signalement : raison (obligatoire) et précisions.
Future<void> showReportDialog(
  BuildContext context, {
  required ReportKind kind,
  required String target,
  required String title,
  String? riwaya,
  Map<String, String> extra = const {},
  VoidCallback? onSent,
}) async {
  final report = await showDialog<Report>(
    context: context,
    builder: (_) => _ReportDialog(
      kind: kind,
      target: target,
      title: title,
      riwaya: riwaya,
      extra: extra,
    ),
  );
  if (report == null || !context.mounted) return;
  final l10n = AppLocalizations.of(context);
  final ok = await Reports.send(report);
  if (ok) onSent?.call();
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(ok ? l10n.reportSent : l10n.reportFailed)),
  );
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog({
    required this.kind,
    required this.target,
    required this.title,
    this.riwaya,
    this.extra = const {},
  });

  final ReportKind kind;
  final String target;
  final String title;
  final String? riwaya;
  final Map<String, String> extra;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  ReportReason? _reason;
  final _details = TextEditingController();

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  bool get _valid =>
      _reason != null &&
      (_reason != ReportReason.other || _details.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.flag_outlined),
          const SizedBox(width: 8),
          Expanded(child: Text(l10n.reportAction)),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Text(l10n.reportReason),
            RadioGroup<ReportReason>(
              groupValue: _reason,
              onChanged: (v) => setState(() => _reason = v),
              child: Column(
                children: [
                  for (final r in ReportReason.forKind(widget.kind))
                    RadioListTile(
                      value: r,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(r.label(l10n)),
                    ),
                ],
              ),
            ),
            TextField(
              controller: _details,
              maxLength: Report.maxDetails,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                labelText: _reason == ReportReason.other
                    ? l10n.reportDetailsRequired
                    : l10n.reportDetails,
                hintText: l10n.reportDetailsHint,
                border: const OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: !_valid
              ? null
              : () => Navigator.pop(
                  context,
                  Report(
                    kind: widget.kind,
                    target: widget.target,
                    reason: _reason!,
                    details: _details.text.trim(),
                    riwaya: widget.riwaya,
                    extra: widget.extra,
                  ),
                ),
          child: Text(l10n.reportSend),
        ),
      ],
    );
  }
}
