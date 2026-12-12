import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models.dart';
import '../theme.dart';
import 'cards.dart';

/// The deck: swipe the top card any way for the next one; tap to open it.
/// The card tilts with your finger, the next card rises as you drag, and a let-go snaps back on a spring.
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

class _CardDeckState extends State<CardDeck> with TickerProviderStateMixin {
  int index = 0;
  Offset drag = Offset.zero;
  late final AnimationController fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 240));
  late final AnimationController back = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  Animation<Offset>? flyAnim, backAnim;

  @override
  void dispose() {
    fly.dispose();
    back.dispose();
    super.dispose();
  }

  Offset get _offset => flyAnim?.value ?? backAnim?.value ?? drag;

  void _release(DragEndDetails d) {
    final v = d.velocity.pixelsPerSecond;
    if (drag.distance > 90 || v.distance > 700) {
      final dir = drag.distance > 0 ? drag / drag.distance : v / v.distance;
      HapticFeedback.lightImpact();
      flyAnim = Tween(begin: drag, end: dir * 900).animate(CurvedAnimation(parent: fly, curve: Curves.easeInCubic));
      fly.forward(from: 0).then((_) {
        if (!mounted) return;
        setState(() {
          index++;
          drag = Offset.zero;
          flyAnim = null;
        });
        widget.onIndex?.call(index);
        if (index >= widget.cards.length) HapticFeedback.mediumImpact();
      });
    } else {
      backAnim = Tween(begin: drag, end: Offset.zero).animate(CurvedAnimation(parent: back, curve: Curves.elasticOut));
      drag = Offset.zero;
      back.forward(from: 0).then((_) {
        if (mounted) setState(() => backAnim = null);
      });
    }
  }

  void _restart() {
    setState(() => index = 0);
    widget.onIndex?.call(0);
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.cards.skip(index).take(3).toList();
    if (left.isEmpty) return _caughtUp();
    return AnimatedBuilder(
      animation: Listenable.merge([fly, back]),
      builder: (_, __) {
        // How far the top card has travelled, 0..1: the cards underneath rise to meet it.
        final p = (_offset.distance / 160).clamp(0.0, 1.0);
        return Stack(children: [
          for (var i = left.length - 1; i >= 1; i--) _under(left[i], i - p),
          _top(left[0]),
        ]);
      },
    );
  }

  Widget _face(DeckCard c, {bool top = false}) => CardFace(c,
      key: ValueKey('face-${c.id}'), district: widget.district, tamil: widget.tamil, active: top, onOpen: () => widget.onOpen(c));

  Widget _under(DeckCard c, double depth) => Positioned.fill(
        child: IgnorePointer(
          child: Transform.translate(
            offset: Offset(0, depth * 12.0),
            child: Transform.scale(
              scale: 1 - depth * .045,
              alignment: Alignment.bottomCenter,
              child: Opacity(opacity: (1 - (depth - 1) * .5).clamp(0.0, 1.0), child: _face(c)),
            ),
          ),
        ),
      );

  Widget _top(DeckCard c) {
    final o = _offset;
    return Positioned.fill(
      child: Transform.translate(
        offset: o,
        child: Transform.rotate(
          angle: o.dx / 900 * pi / 7,
          child: GestureDetector(
            onTap: () => widget.onOpen(c),
            onLongPress: widget.onSave == null ? null : () {
              HapticFeedback.mediumImpact();
              widget.onSave!(c);
            },
            onPanStart: (_) {
              back.stop();
              backAnim = null;
            },
            onPanUpdate: (d) => setState(() => drag += d.delta),
            onPanEnd: _release,
            child: Semantics(
              button: true,
              label: '${c.headline}. Tap to open, swipe for next.',
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .10 + min(o.distance / 1600, .12)), blurRadius: 24, offset: const Offset(0, 10))],
                ),
                child: _face(c, top: true),
              ),
            ),
          ),
        ),
      ),
    );
  }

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
