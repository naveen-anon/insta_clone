import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insta_clone/main.dart';
import 'package:insta_clone/models/user_model.dart';
import 'package:insta_clone/services/firestore_service.dart';

void main() {
  testWidgets('signed-out users land on the login screen', (tester) async {
    await tester.pumpWidget(
      InstaCloneApp(authStateChanges: Stream<User?>.value(null)),
    );
    await tester.pumpAndSettle();

    expect(find.text('insta_clone'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('Sign up'), findsNothing);
  });

  test('AppUser survives a toMap/fromMap round trip', () {
    final user = AppUser(
      uid: 'uid1',
      username: 'Ada',
      email: 'ada@example.com',
      bio: 'hi',
      createdAt: DateTime.utc(2024, 1, 2),
    );

    final map = user.toMap();
    expect(map['usernameLower'], 'ada');

    final parsed = AppUser.fromMap(map, 'uid1');
    expect(parsed.username, 'Ada');
    expect(parsed.createdAt.millisecondsSinceEpoch,
        DateTime.utc(2024, 1, 2).millisecondsSinceEpoch);
  });

  test('AppUser.fromMap accepts a Firestore Timestamp for createdAt', () {
    final date = DateTime.utc(2025, 6, 1, 12);
    final parsed = AppUser.fromMap(
      {'username': 'bob', 'createdAt': Timestamp.fromDate(date)},
      'uid2',
    );

    expect(parsed.createdAt, date);
  });

  test('conversation ids are deterministic and order-independent', () {
    final fs = FirestoreService();
    expect(fs.conversationIdFor('bob', 'ada'), 'ada_bob');
    expect(fs.conversationIdFor('ada', 'bob'), 'ada_bob');
  });

  test('storage paths are recovered from download URLs', () {
    expect(
      FirestoreService.storagePathFromDownloadUrl(
        'https://firebasestorage.googleapis.com/v0/b/demo.appspot.com/o/'
        'posts%2Fuid1%2F1700000000000.jpg?alt=media&token=abc',
      ),
      'posts/uid1/1700000000000.jpg',
    );
    expect(
      FirestoreService.storagePathFromDownloadUrl('not-a-storage-url'),
      isNull,
    );
  });
}
