import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import '../account/account_service.dart';
import '../app/hijri_date.dart';
import '../firebase/firebase_boot.dart';
import 'inbox.dart';

/// Adresse de contact de l'app (à changer ici seulement).
const contactEmail = 'admin@preprodlab.com';

/// Sujets proposés dans le formulaire.
enum ContactTopic { question, suggestion, bug, content, other }

/// Envoi et lecture des messages du formulaire (Firestore `messages`).
abstract final class ContactMessages {
  static const maxMessage = 2000;

  /// Remplacé dans les tests.
  static Future<bool> Function(Map<String, Object?> data) send = _send;

  static Future<bool> _send(Map<String, Object?> data) async {
    if (!await FirebaseBoot.ensure()) return false;
    try {
      await FirebaseFirestore.instance
          .collection('messages')
          .add({
            ...data,
            'senderUid': FirebaseAuth.instance.currentUser!.uid,
            'status': 'new',
            'createdAt': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 15));
      return true;
    } catch (e) {
      debugPrint('Message non envoyé : $e');
      return false;
    }
  }

  /// Messages envoyés depuis ce compte, avec la réponse de l'admin, les
  /// plus récents d'abord (tri ici : pas d'index composé à créer).
  static Future<List<Map<String, dynamic>>> mine() async {
    if (!await FirebaseBoot.ensure()) return const [];
    final snap = await FirebaseFirestore.instance
        .collection('messages')
        .where('senderUid', isEqualTo: FirebaseAuth.instance.currentUser!.uid)
        .get()
        .timeout(const Duration(seconds: 15));
    final list = [
      for (final d in snap.docs) {...d.data(), 'id': d.id},
    ];
    list.sort(
      (a, b) => millisOf(b['createdAt']).compareTo(millisOf(a['createdAt'])),
    );
    return list;
  }

  /// Réponse de l'admin, lue par l'auteur dans « Mes messages ».
  static Future<void> reply(String id, String text) =>
      FirebaseFirestore.instance.collection('messages').doc(id).update({
        'reply': text,
        'repliedAt': FieldValue.serverTimestamp(),
        'status': 'done',
      });

  static Future<List<Map<String, dynamic>>> latest({int limit = 200}) async {
    final snap = await FirebaseFirestore.instance
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return [
      for (final d in snap.docs) {...d.data(), 'id': d.id},
    ];
  }

  static Future<void> setStatus(String id, String status) => FirebaseFirestore
      .instance
      .collection('messages')
      .doc(id)
      .update({'status': status});
}

/// Date Firestore en millisecondes (0 si absente).
int millisOf(Object? t) => switch (t) {
  Timestamp t => t.millisecondsSinceEpoch,
  DateTime d => d.millisecondsSinceEpoch,
  int ms => ms,
  _ => 0,
};

String topicLabel(AppLocalizations l10n, ContactTopic t) => switch (t) {
  ContactTopic.question => l10n.contactTopicQuestion,
  ContactTopic.suggestion => l10n.contactTopicSuggestion,
  ContactTopic.bug => l10n.contactTopicBug,
  ContactTopic.content => l10n.contactTopicContent,
  ContactTopic.other => l10n.contactTopicOther,
};

Future<String> _version() async {
  try {
    final i = await PackageInfo.fromPlatform();
    return '${i.version}+${i.buildNumber}';
  } catch (_) {
    return '?';
  }
}

/// « Nous contacter » : e-mail direct ou formulaire.
class ContactScreen extends StatefulWidget {
  const ContactScreen({super.key});

  @override
  State<ContactScreen> createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  var _topic = ContactTopic.question;
  final _message = TextEditingController();
  final _email = TextEditingController();
  var _sending = false;

  /// Joindre le nom et l'e-mail du compte Google (case à cocher, décochée
  /// au départ).
  var _attach = false;

  /// Messages déjà envoyés et réponses de l'admin.
  late Future<List<Map<String, dynamic>>> _mine = _loadMine();

  Future<List<Map<String, dynamic>>> _loadMine() async {
    try {
      final list = await ContactMessages.mine();
      await contactInbox.repliesSeen(list);
      return list;
    } catch (_) {
      return const [];
    }
  }

  @override
  void dispose() {
    _message.dispose();
    _email.dispose();
    super.dispose();
  }

  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool get _emailOk =>
      _email.text.trim().isEmpty || _emailPattern.hasMatch(_email.text.trim());

  bool get _valid => _message.text.trim().length >= 5 && _emailOk;

  Future<void> _mail() async {
    final l10n = AppLocalizations.of(context);
    final version = await _version();
    final uri = Uri(
      scheme: 'mailto',
      path: contactEmail,
      query: _encode({
        'subject': l10n.contactMailSubject,
        'body': '\n\n---\nImtidad $version',
      }),
    );
    final ok = await launchUrl(uri).catchError((_) => false);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.contactNoMailApp(contactEmail))),
      );
    }
  }

  // Uri(queryParameters) code les espaces en « + », mal lu par certaines
  // applications de messagerie.
  static String _encode(Map<String, String> p) => p.entries
      .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
      .join('&');

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    setState(() => _sending = true);
    final ok = await ContactMessages.send({
      'topic': _topic.name,
      'message': _message.text.trim(),
      'email': _email.text.trim().isEmpty && _attach
          ? account.email ?? ''
          : _email.text.trim(),
      if (_attach && (account.displayName?.isNotEmpty ?? false))
        'name': account.displayName,
      'lang': lang,
      'version': await _version(),
    });
    if (!mounted) return;
    setState(() => _sending = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? l10n.contactSent : l10n.contactFailed)),
    );
    if (ok) {
      _message.clear();
      _email.clear();
      // La réponse arrivera dans « Mes messages », avec une notification.
      await InboxWatch.sent(lang);
      setState(() => _mine = _loadMine());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.contactTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.contactIntro),
          const SizedBox(height: 16),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(
                Icons.mail_outline,
                color: SectionColors.coran,
              ),
              title: Text(l10n.contactByMail),
              subtitle: Text(contactEmail, textDirection: TextDirection.ltr),
              trailing: const Icon(Icons.open_in_new),
              onTap: _mail,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            l10n.contactForm,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ContactTopic>(
            initialValue: _topic,
            decoration: InputDecoration(
              labelText: l10n.contactTopic,
              border: const OutlineInputBorder(),
            ),
            items: [
              for (final t in ContactTopic.values)
                DropdownMenuItem(value: t, child: Text(topicLabel(l10n, t))),
            ],
            onChanged: (t) => setState(() => _topic = t ?? _topic),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _message,
            minLines: 5,
            maxLines: 10,
            maxLength: ContactMessages.maxMessage,
            decoration: InputDecoration(
              labelText: l10n.contactMessage,
              border: const OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
            onChanged: (_) => setState(() {}),
          ),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: l10n.contactEmail,
              helperText: l10n.contactEmailHelp,
              helperMaxLines: 2,
              errorText: _emailOk ? null : l10n.contactEmailInvalid,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (account.isGoogle && account.email != null)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _attach,
              onChanged: (v) => setState(() => _attach = v ?? false),
              title: Text(l10n.contactAttachIdentity),
              subtitle: Text(
                [
                  if (account.displayName?.isNotEmpty ?? false)
                    account.displayName!,
                  account.email!,
                ].join(' · '),
              ),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: !_valid || _sending ? null : _send,
            icon: _sending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
            label: Text(l10n.contactSend),
          ),
          const SizedBox(height: 8),
          Text(l10n.contactRepliesHere, style: theme.textTheme.bodySmall),
          FutureBuilder(
            future: _mine,
            builder: (context, snap) {
              final list = snap.data ?? const [];
              if (list.isEmpty) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 24),
                  Text(
                    l10n.contactMine,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  for (final m in list) _MyMessage(m),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Un message envoyé et, s'il y en a une, la réponse d'Imtidad.
class _MyMessage extends StatelessWidget {
  const _MyMessage(this.m);

  final Map<String, dynamic> m;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final reply = (m['reply'] as String?) ?? '';
    final date = (m['createdAt'] as Timestamp?)?.toDate();
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (date != null)
              Text(
                latinDigits(DateFormat.yMd().add_Hm().format(date)),
                style: theme.textTheme.bodySmall,
              ),
            const SizedBox(height: 4),
            SelectableText('${m['message']}'),
            const SizedBox(height: 8),
            if (reply.isEmpty)
              Text(
                l10n.contactWaiting,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontStyle: FontStyle.italic,
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.contactAnswer,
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
          ],
        ),
      ),
    );
  }
}
