import 'package:flutter_test/flutter_test.dart';
import 'package:insta_clone/main.dart';
import 'package:flutter/material.dart';

void main() {
  testWidgets('Instagram clone app launches', (WidgetTester tester) async {
    await tester.pumpWidget(const InstaCloneApp());

    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
