import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yappp/features/posts/domain/entities/post.dart';
import 'package:yappp/features/posts/presentation/screens/post_detail_screen.dart';

void main() {
  testWidgets('PostDetailScreen renders editorial layout without likes', (
    tester,
  ) async {
    final post = Post(
      id: 'p1',
      authorId: 'u1',
      authorName: 'Mira',
      authorHandle: '@mira',
      title: 'Thoughts before bed',
      body: 'Quiet evening walk after the rain.',
      tone: 'Thoughtful',
      createdAt: DateTime.utc(2026, 12, 28),
    );

    await tester.pumpWidget(MaterialApp(home: PostDetailScreen(post: post)));

    expect(find.text('Mira'), findsOneWidget);
    expect(find.text('@mira'), findsNWidgets(2));
    expect(find.text('THOUGHTFUL  ·  28 DEC 2026'), findsOneWidget);
    expect(find.text('Thoughts before bed'), findsOneWidget);
    expect(find.text('Quiet evening walk after the rain.'), findsOneWidget);
    expect(find.textContaining('Like'), findsNothing);
    expect(find.textContaining('Comment'), findsNothing);
  });
}
