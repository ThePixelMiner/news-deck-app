import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models.dart';
import '../theme.dart';
import 'cards.dart';

/// The feed: one story per screen. Swipe up for the next, down to go back, tap to open.
/// The card you leave sinks back under the next one, like a stack.
class CardDeck extends StatefulWidget {
  const CardDeck({
    super.key,
    required this.cards,
    required this.district,
    required this.tamil,
    required this.onOpen,
    this.onIndex,
    this.onRefresh,
    this.onSave,
  });
  final List<DeckCard> cards;
  final String district;
  final bool tamil;
  final void Function(DeckCard) onOpen;
  final void Function(int)? onIndex;
  final VoidCallback? onRefresh;
  /// Long-press: save the story for later.
  final void Function(DeckCard)? onSave;

  @override
  State<CardDeck> createState() => _CardDeckState();
}

class _CardDeckState extends State<CardDeck> {
  final PageController pc = PageController();
  int index = 0;

  @override
  void dispose() {
    pc.dispose();
    super.dispose();
  }

  void _restart() {
    pc.animateToPage(0, duration: Duration(milliseconds: 300 + 20 * min(index, 20)), curve: Curves.easeInOutCubic);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final h = box.maxHeight;
        return PageView.builder(
          controller: pc,
          scrollDirection: Axis.vertical,
          itemCount: widget.cards.length + 1,
          onPageChanged: (i) {
            setState(() => index = i);
            widget.onIndex?.call(i);
            i >= widget.cards.length ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick();
          },
          itemBuilder: (_, i) => AnimatedBuilder(
            animation: pc,
            child: i >= widget.cards.length ? _caughtUp() : _card(widget.cards[i], i),
            builder: (_, child) {
              final page = pc.hasClients && pc.position.haveDimensions ? pc.page! : index.toDouble();
              final d = i - page; // < 0: this card is being left behind
              if (d >= 0) return child!;
              // Like a stack of cards: the one you leave stays put, sinks back and dims while the next slides over it.
              final t = (-d).clamp(0.0, 1.0);
              return Transform.translate(
                offset: Offset(0, t * h),
                child: Transform.scale(
                  scale: 1 - .07 * t,
                  child: Stack(fit: StackFit.expand, children: [
                    child!,
                    IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: .45 * t), borderRadius: BorderRadius.circular(24)))),
                  ]),
                ),
              );
            },
          ),
        );
      });

  Widget _card(DeckCard c, int i) => GestureDetector(
        onTap: () => widget.onOpen(c),
        onLongPress: widget.onSave == null ? null : () {
          HapticFeedback.mediumImpact();
          widget.onSave!(c);
        },
        child: Semantics(
          button: true,
          label: '${c.headline}. Tap to open, swipe up for next, down for previous.',
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .12), blurRadius: 24, offset: const Offset(0, 10))],
            ),
            child: CardFace(c, key: ValueKey('face-${c.id}'), district: widget.district, tamil: widget.tamil,
                active: i == index, onOpen: () => widget.onOpen(c)),
          ),
        ),
      );

  // The finish line: what you just read, and when there'll be more.
  Widget _caughtUp() {
    final t = widget.tamil;
    final local = widget.cards.where((c) => c.scope == 'local').length;
    final tn = widget.cards.where((c) => c.scope == 'tn').length;
    final far = widget.cards.length - local - tn;
    return Container(
      decoration: BoxDecoration(color: Brand.ink, borderRadius: BorderRadius.circular(24)),
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.check_circle, color: Brand.local, size: 40),
        const SizedBox(height: 16),
        Text(t ? 'அனைத்தும் படித்துவிட்டீர்கள்' : "You're caught up", style: Brand.headline(36, color: Colors.white, tamil: t)),
        const SizedBox(height: 10),
        Text(
          t
              ? '${widget.cards.length} செய்திகள்: ${widget.district} $local, தமிழ்நாடு $tn, இந்தியா & உலகம் $far.'
              : '${widget.cards.length} stories: $local from ${widget.district}, $tn from Tamil Nadu, $far from India and the world.',
          style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.4),
        ),
        const SizedBox(height: 6),
        Text(t ? 'புதிய செய்திகள் ஒவ்வொரு 15 நிமிடமும் வரும்.' : 'New stories land every 15 minutes.',
            style: const TextStyle(color: Colors.white54, fontSize: 13.5)),
        const Spacer(),
        Row(children: [
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Brand.paper, foregroundColor: Brand.ink, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: widget.onRefresh,
              child: Text(t ? 'புதியவற்றைப் பார்' : 'Check for new', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white38), padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _restart,
              child: Text(t ? 'மீண்டும் தொடங்கு' : 'Start again', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// Grey placeholder deck while the edition loads.
class DeckSkeleton extends StatelessWidget {
  const DeckSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Pulse(
        child: Stack(children: [
          Positioned.fill(
            child: Transform.translate(
              offset: const Offset(0, 12),
              child: Transform.scale(scale: .955, alignment: Alignment.bottomCenter, child: _box(const Color(0xFFE4DED4))),
            ),
          ),
          Positioned.fill(child: _box(Brand.line)),
          Positioned(
            left: 22,
            right: 60,
            bottom: 28,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _bar(90, 22),
              const SizedBox(height: 14),
              _bar(double.infinity, 26),
              const SizedBox(height: 8),
              _bar(180, 26),
            ]),
          ),
        ]),
      );

  Widget _box(Color c) => DecoratedBox(decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(24)));
  Widget _bar(double w, double h) => Container(width: w, height: h, decoration: BoxDecoration(color: const Color(0xFFCFC8BC), borderRadius: BorderRadius.circular(8)));
}

/// Gentle breathing opacity for loading placeholders.
class Pulse extends StatefulWidget {
  const Pulse({super.key, required this.child});
  final Widget child;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: Tween(begin: .55, end: 1.0).animate(c), child: widget.child);
}
