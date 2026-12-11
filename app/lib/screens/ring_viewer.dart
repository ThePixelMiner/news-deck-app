import 'dart:async';
import 'package:flutter/material.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/cards.dart';

/// A topic catch-up: one slide per story (3-6), 5 s each. 'Open full story' opens that slide's card. Tap right = next, left = back, swipe down = close.
class RingViewer extends StatefulWidget {
  const RingViewer({super.key, required this.rings, required this.start, required this.district, required this.onOpenStory});
  final List<Ring> rings;
  final int start;
  final String district;
  final void Function(String cardId) onOpenStory;

  @override
  State<RingViewer> createState() => _RingViewerState();
}

class _RingViewerState extends State<RingViewer> with SingleTickerProviderStateMixin {
  late int ring = widget.start;
  int slide = 0;
  late final AnimationController t = AnimationController(vsync: this, duration: const Duration(seconds: 5))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _next();
    })
    ..forward();

  Ring get r => widget.rings[ring];

  void _next() {
    setState(() {
      if (slide < r.slides.length - 1) {
        slide++;
      } else if (ring < widget.rings.length - 1) {
        ring++;
        slide = 0;
      } else {
        unawaited(Navigator.of(context).maybePop());
        return;
      }
    });
    t.forward(from: 0);
  }

  void _back() {
    setState(() => slide = slide > 0 ? slide - 1 : 0);
    t.forward(from: 0);
  }

  @override
  void dispose() {
    t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = r.slides[slide];
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) > 300) Navigator.of(context).pop();
        },
        onTapUp: (d) => d.localPosition.dx < MediaQuery.sizeOf(context).width * .35 ? _back() : _next(),
        child: Stack(fit: StackFit.expand, children: [
          CardPhoto(s.imageUrl ?? r.imageUrl, r.badge),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.4, .8], colors: [Colors.transparent, Color(0xE0000000)]))),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                AnimatedBuilder(
                  animation: t,
                  builder: (_, __) => Row(children: [
                    for (var i = 0; i < r.slides.length; i++)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          height: 3,
                          child: LinearProgressIndicator(
                            value: i < slide ? 1 : (i == slide ? t.value : 0),
                            backgroundColor: Colors.white30,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  ScopeBadge(r.badge, district: widget.district),
                  const SizedBox(width: 8),
                  Text(r.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close, color: Colors.white)),
                ]),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.title, style: Brand.headline(30, color: Colors.white)),
                    const SizedBox(height: 8),
                    Text(s.text, style: const TextStyle(color: Colors.white, fontSize: 15.5)),
                    const SizedBox(height: 14),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Brand.paper, foregroundColor: Brand.ink),
                      onPressed: () => widget.onOpenStory(s.cardId),
                      child: const Text('Open full story'),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
