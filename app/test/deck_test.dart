import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:news_deck/models.dart';
import 'package:news_deck/widgets/card_deck.dart';
import 'feed_test.dart' show card;

void main() {
  testWidgets('old deck swipe', (t) async {
    int? idx;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: CardDeck(cards: [for (var i = 0; i < 5; i++) card(i)], district: 'Chennai', tamil: false, onOpen: (_) {}, onIndex: (i) => idx = i))));
    for (var k = 1; k <= 3; k++) {
      await t.drag(find.byType(CardDeck), const Offset(0, -350));
      for (var f = 0; f < 60; f++) { await t.pump(const Duration(milliseconds: 16)); }
      expect(idx, k);
    }
  });
}
