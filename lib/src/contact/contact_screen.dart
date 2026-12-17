import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import '../firebase/firebase_boot.dart';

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
      'email': _email.text.trim(),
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
      setState(() {});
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
        ],
      ),
    );
  }
}
