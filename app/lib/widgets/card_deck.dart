import 'dart:math';
import 'package:flutter/material.dart';
import '../models.dart';
import 'cards.dart';

/// The deck: swipe the top card any way to get the next one; tap to open it.
class CardDeck extends StatefulWidget {
  const CardDeck({super.key, required this.cards, required this.district, required this.tamil, required this.onOpen, this.onEnd});
  final List<DeckCard> cards;
  final String district;
  final bool tamil;
  final void Function(DeckCard) onOpen;
  final VoidCallback? onEnd;

  @override
  State<CardDeck> createState() => _CardDeckState();
}

class _CardDeckState extends State<CardDeck> with SingleTickerProviderStateMixin {
  int index = 0;
  Offset drag = Offset.zero;
  late final AnimationController fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  Animation<Offset>? flyAnim;

  @override
  void dispose() {
    fly.dispose();
    super.dispose();
  }

  void _release(DragEndDetails d) {
    final v = d.velocity.pixelsPerSecond;
    if (drag.distance > 90 || v.distance > 700) {
      final dir = drag.distance > 0 ? drag / drag.distance : v / v.distance;
      flyAnim = Tween(begin: drag, end: dir * 900).animate(CurvedAnimation(parent: fly, curve: Curves.easeIn));
      fly.forward(from: 0).then((_) {
        setState(() {
          index++;
          drag = Offset.zero;
          flyAnim = null;
        });
        if (index >= widget.cards.length) widget.onEnd?.call();
      });
    } else {
      setState(() => drag = Offset.zero);
    }
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.cards.skip(index).take(3).toList();
    if (left.isEmpty) return _caughtUp();
    return Stack(children: [
      for (var i = left.length - 1; i >= 0; i--)
        if (i == 0) _top(left[0]) else _under(left[i], i),
    ]);
  }

  Widget _face(DeckCard c) => CardFace(c, district: widget.district, tamil: widget.tamil);

  Widget _under(DeckCard c, int depth) => Positioned.fill(
        child: Transform.translate(
          offset: Offset(0, depth * 10.0),
          child: Transform.scale(scale: 1 - depth * .04, child: _face(c)),
        ),
      );

  Widget _top(DeckCard c) => Positioned.fill(
        child: AnimatedBuilder(
          animation: fly,
          builder: (_, child) {
            final o = flyAnim?.value ?? drag;
            return Transform.translate(offset: o, child: Transform.rotate(angle: o.dx / 900 * pi / 6, child: child));
          },
          child: GestureDetector(
            onTap: () => widget.onOpen(c),
            onPanUpdate: (d) => setState(() => drag += d.delta),
            onPanEnd: _release,
            child: Semantics(button: true, label: '${c.headline}. Tap to open, swipe for next.', child: _face(c)),
          ),
        ),
      );

  Widget _caughtUp() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text("You're caught up", style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 6),
          const Text('Next edition at 7 PM. Rings update all day.'),
          const SizedBox(height: 14),
          FilledButton(onPressed: () => setState(() => index = 0), child: const Text('Start the deck again')),
        ]),
      );
}
