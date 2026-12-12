import 'dart:math';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models.dart';
import '../theme.dart';
import 'framing.dart';
import 'story_page.dart';
import 'trust.dart';

/// The feed: one story per screen, then "you're caught up".
/// Swipe up for the next, down to go back; tap or swipe left to open; long-press to save.
/// The story you leave sinks back under the next one.
class StoryFeed extends StatefulWidget {
  const StoryFeed({
    super.key,
    required this.cards,
    required this.district,
    required this.onOpen,
    required this.onFraming,
    this.onIndex,
    this.onRefresh,
    this.onSave,
    this.onShareTop,
    this.top = 0,
    this.bottom = 0,
    this.edition = '',
  });
  final List<DeckCard> cards;
  final String district, edition;
  final void Function(DeckCard) onOpen, onFraming;
  final void Function(int story)? onIndex;
  final VoidCallback? onRefresh, onShareTop;
  final void Function(DeckCard)? onSave;
  final double top, bottom;

  @override
  State<StoryFeed> createState() => StoryFeedState();
}

class StoryFeedState extends State<StoryFeed> {
  final PageController pc = PageController();
  int page = 0;

  @override
  void dispose() {
    pc.dispose();
    super.dispose();
  }

  void toStart() => pc.hasClients ? pc.animateToPage(0, duration: Duration(milliseconds: 300 + 20 * min(page, 20)), curve: Curves.easeInOutCubic) : null;
  void toIndex(int i) => pc.hasClients ? pc.jumpToPage(i) : null;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final h = box.maxHeight;
        final n = widget.cards.length;
        return ScrollConfiguration(
          // Mouse and trackpad drags swipe too (web, desktop).
          behavior: ScrollConfiguration.of(context).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
          child: PageView.builder(
            controller: pc,
            scrollDirection: Axis.vertical,
            itemCount: n + 1,
            onPageChanged: (i) {
              setState(() => page = i);
              widget.onIndex?.call(i);
              i >= n ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick();
            },
            itemBuilder: (_, i) => AnimatedBuilder(
              animation: pc,
              child: i >= n ? _caughtUp() : _story(widget.cards[i], i),
              builder: (_, child) {
                final p = pc.hasClients && pc.position.haveDimensions ? pc.page! : page.toDouble();
                final d = i - p;
                if (d >= 0) return child!;
                final t = (-d).clamp(0.0, 1.0);
                return Transform.translate(
                  offset: Offset(0, t * h),
                  child: Transform.scale(
                    scale: 1 - .06 * t,
                    child: Stack(fit: StackFit.expand, children: [
                      child!,
                      IgnorePointer(child: ColoredBox(color: Colors.black.withValues(alpha: .5 * t))),
                    ]),
                  ),
                );
              },
            ),
          ),
        );
      });

  Widget _story(DeckCard c, int i) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onOpen(c),
        onLongPress: widget.onSave == null ? null : () {
          HapticFeedback.mediumImpact();
          widget.onSave!(c);
        },
        // Swipe left: open the full story (like Inshorts).
        onHorizontalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) < -250) {
            HapticFeedback.lightImpact();
            widget.onOpen(c);
          }
        },
        child: Semantics(
          label: '${c.headline}. Swipe up for next, tap to open.',
          child: StoryPage(c, key: ValueKey('page-${c.id}'), active: i == page, district: widget.district, top: widget.top, bottom: widget.bottom,
              onOpen: () => widget.onOpen(c), onFraming: () => widget.onFraming(c)),
        ),
      );

  // A clear finish line, with a balance check of how the edition's reports framed things.
  Widget _caughtUp() {
    final cards = widget.cards;
    final local = cards.where((c) => c.scope == 'local').length;
    final tn = cards.where((c) => c.scope == 'tn').length;
    final mins = max(1, (cards.length * 20 / 60).round());
    final all = {for (final k in stances) k: cards.fold<int>(0, (a, c) => a + (c.framing[k] ?? 0))};
    final total = all.values.fold(0, (a, b) => a + b);
    int pct(String k) => total == 0 ? 0 : (all[k]! * 100 / total).round();
    final places = [if (local > 0) widget.district, if (tn > 0) 'Tamil Nadu', 'India and the world'];
    return Container(
      color: Brand.paper,
      padding: EdgeInsets.fromLTRB(26, widget.top + 6, 26, widget.bottom + 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Spacer(flex: 2),
        Container(
          width: 64, height: 64,
          decoration: const BoxDecoration(color: Brand.ink, shape: BoxShape.circle),
          child: const Icon(Icons.check_rounded, color: Colors.white, size: 34),
        ),
        const SizedBox(height: 26),
        Text("You're caught up.", style: Brand.serif(40)),
        const SizedBox(height: 12),
        Text('${cards.length} stories in about $mins minutes. ${places.join(', ')}.',
            style: const TextStyle(fontSize: 16, height: 1.5, color: Brand.mute)),
        const SizedBox(height: 28),
        Text("HOW YOUR EDITION'S REPORTS WERE FRAMED", style: Brand.label(size: 11)),
        const SizedBox(height: 10),
        FramingBar(all, height: 8),
        const SizedBox(height: 8),
        Row(children: [
          Text('${pct('supportive')}% supportive', style: const TextStyle(fontSize: 12.5, color: supColor, fontWeight: FontWeight.w700)),
          const Spacer(),
          Text('${pct('neutral')}% neutral', style: const TextStyle(fontSize: 12.5, color: Brand.mute, fontWeight: FontWeight.w700)),
          const Spacer(),
          Text('${pct('critical')}% critical', style: const TextStyle(fontSize: 12.5, color: criColor, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 28),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: Brand.ink, borderRadius: BorderRadius.circular(18)),
          child: const Text('New stories land through the day. We only alert you if something big breaks.',
              style: TextStyle(color: Colors.white, fontSize: 15, height: 1.45)),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: Brand.ink, side: const BorderSide(color: Brand.ink, width: 1.5), padding: const EdgeInsets.symmetric(vertical: 15)),
            onPressed: widget.onShareTop,
            child: const Text("Share today's top 3", style: TextStyle(fontWeight: FontWeight.w700)),
          )),
          const SizedBox(width: 10),
          Expanded(child: OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: Brand.ink, side: const BorderSide(color: Brand.line, width: 1.5), padding: const EdgeInsets.symmetric(vertical: 15)),
            onPressed: () {
              widget.onRefresh?.call();
              toStart();
            },
            child: const Text('Check for new', style: TextStyle(fontWeight: FontWeight.w700)),
          )),
        ]),
        const Spacer(),
      ]),
    );
  }
}
