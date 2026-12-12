import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:news_deck/models.dart';
import 'package:news_deck/widgets/story_feed.dart';

DeckCard card(int i) => DeckCard.fromJson({
      'id': 'c$i', 'story_id': 's$i', 'style': 'photo', 'scope': 'local', 'headline': 'Headline number $i',
      'created_at': DateTime.now().toIso8601String(), 'summary': 'Summary $i', 'source_count': 2, 'outlet': 'Test',
    });

void main() {
  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('swipe up moves on ($kind)', (t) async {
      int? idx;
      await t.pumpWidget(MaterialApp(
        scrollBehavior: const MaterialScrollBehavior().copyWith(dragDevices: PointerDeviceKind.values.toSet()),
        home: Scaffold(
          body: StoryFeed(
            cards: [for (var i = 0; i < 5; i++) card(i)],
            cover: const ColoredBox(color: Colors.white, child: Center(child: Text('COVER'))),
            district: 'Chennai', tamil: false,
            onOpen: (_) {}, onTap: () {}, onIndex: (i) => idx = i,
          ),
        ),
      ));
      await t.drag(find.byType(StoryFeed), const Offset(0, -350), kind: kind);
      for (var f = 0; f < 60; f++) { await t.pump(const Duration(milliseconds: 16)); }
      expect(idx, 0);
      await t.drag(find.byType(StoryFeed), const Offset(0, -350), kind: kind);
      for (var f = 0; f < 60; f++) { await t.pump(const Duration(milliseconds: 16)); }
      expect(idx, 1);
    });
  }
}
