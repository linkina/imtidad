import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/contact/inbox.dart';
import 'package:imtidad/src/prayer/prayer_notifications.dart';

void main() {
  Map<String, dynamic> msg(String status, int ms) => {
    'status': status,
    'createdAt': Timestamp.fromMillisecondsSinceEpoch(ms),
  };

  test('seuls les messages nouveaux et pas encore annoncés sont annoncés', () {
    final latest = [msg('new', 300), msg('done', 250), msg('new', 200)];
    expect(freshMessages(latest, 0), hasLength(2));
    expect(
      freshMessages(latest, 200).single['createdAt'],
      latest.first['createdAt'],
    );
    expect(freshMessages(latest, 300), isEmpty);
    // Message pas encore daté par le serveur : jamais annoncé deux fois.
    expect(
      freshMessages([
        {'status': 'new'},
      ], 0),
      isEmpty,
    );
  });

  test('date la plus récente des messages', () {
    expect(newestMillis([]), 0);
    expect(newestMillis([msg('new', 200), msg('done', 500)]), 500);
  });

  test('la notification ouvre les messages reçus', () {
    expect(notificationUri(InboxWatch.payload)!.host, 'messages');
    expect(notificationUri(InboxWatch.replyPayload)!.host, 'contact');
  });

  test('réponses pas encore vues par l\'auteur', () {
    Map<String, dynamic> mine(String reply, int ms) => {
      'reply': reply,
      'repliedAt': Timestamp.fromMillisecondsSinceEpoch(ms),
    };
    final list = [mine('Wa alaykum salam', 400), mine('', 0), mine('Ok', 100)];
    expect(unseenReplies(list, 0), hasLength(2));
    expect(unseenReplies(list, 100).single['reply'], 'Wa alaykum salam');
    expect(unseenReplies(list, 400), isEmpty);
    expect(newestMillis(list, 'repliedAt'), 400);
  });
}
