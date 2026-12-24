import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../app/hijri_date.dart';
import 'contact_screen.dart';
import 'inbox.dart';

/// « Messages reçus » (admin) : messages du formulaire « Nous contacter »,
/// les plus récents d'abord, ceux à traiter en gras.
class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  late Future<List<Map<String, dynamic>>> _list = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    final list = await ContactMessages.latest();
    await InboxWatch.seen(list);
    return list;
  }

  Future<void> _reload() async {
    setState(() => _list = _load());
    await _list;
    await contactInbox.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.inboxTitle)),
      body: FutureBuilder(
        future: _list,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          final list = snap.data;
          if (list == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(
                    l10n.inboxHelp,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(child: Text(l10n.adminMessagesNone)),
                  ),
                for (final m in list) _tile(context, l10n, m),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Réponse écrite ici, lue par l'auteur dans « Nous contacter ».
  Future<void> _replyInApp(String id) async {
    final l10n = AppLocalizations.of(context);
    final text = await showDialog<String>(
      context: context,
      builder: (context) => const _ReplyDialog(),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    try {
      await ContactMessages.reply(id, text.trim());
      contactInbox.markedDone();
      if (mounted) setState(() => _list = _load());
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.inboxReplyFailed)));
    }
  }

  Widget _tile(
    BuildContext context,
    AppLocalizations l10n,
    Map<String, dynamic> m,
  ) {
    final theme = Theme.of(context);
    final isNew = m['status'] == 'new';
    final email = (m['email'] as String?) ?? '';
    final name = (m['name'] as String?) ?? '';
    final reply = (m['reply'] as String?) ?? '';
    final date = (m['createdAt'] as Timestamp?)?.toDate();
    final topic =
        ContactTopic.values
            .where((t) => t.name == m['topic'])
            .map((t) => topicLabel(l10n, t))
            .firstOrNull ??
        '${m['topic']}';
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (isNew)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Badge(label: Text(l10n.inboxNew)),
                  ),
                Expanded(
                  child: Text(
                    topic,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: isNew ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
                if (date != null)
                  Text(
                    latinDigits(DateFormat.yMd().add_Hm().format(date)),
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            SelectableText(
              '${m['message']}',
              style: TextStyle(
                fontWeight: isNew ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              [
                if (name.isNotEmpty) name,
                if (email.isNotEmpty) email,
                '${m['lang']}',
                '${m['version']}',
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
            if (reply.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 8, right: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.inboxReplied,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      reply,
                      style: TextStyle(
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              children: [
                if (reply.isEmpty)
                  TextButton.icon(
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text(l10n.inboxReplyInApp),
                    onPressed: () => _replyInApp(m['id'] as String),
                  ),
                if (email.isNotEmpty)
                  TextButton.icon(
                    icon: const Icon(Icons.reply),
                    label: Text(l10n.inboxReply),
                    onPressed: () => launchUrl(
                      Uri(
                        scheme: 'mailto',
                        path: email,
                        query:
                            'subject=${Uri.encodeComponent(l10n.inboxReplySubject)}',
                      ),
                    ).catchError((_) => false),
                  ),
                if (isNew)
                  TextButton.icon(
                    icon: const Icon(Icons.check_circle_outline),
                    label: Text(l10n.adminReportDone),
                    onPressed: () async {
                      await ContactMessages.setStatus(
                        m['id'] as String,
                        'done',
                      );
                      contactInbox.markedDone();
                      if (mounted) setState(() => _list = _load());
                    },
                  )
                else
                  const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.check),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Fenêtre pour écrire la réponse.
class _ReplyDialog extends StatefulWidget {
  const _ReplyDialog();

  @override
  State<_ReplyDialog> createState() => _ReplyDialogState();
}

class _ReplyDialogState extends State<_ReplyDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupDialog(
      icon: Icons.reply,
      title: Text(l10n.inboxReplyInApp),
      content: TextField(
        controller: _text,
        autofocus: true,
        minLines: 4,
        maxLines: 10,
        maxLength: ContactMessages.maxMessage,
        decoration: InputDecoration(
          hintText: l10n.inboxReplyHint,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: _text.text.trim().isEmpty
              ? null
              : () => Navigator.of(context).pop(_text.text),
          child: Text(l10n.contactSend),
        ),
      ],
    );
  }
}
