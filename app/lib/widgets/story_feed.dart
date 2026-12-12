import 'dart:math';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models.dart';
import '../theme.dart';
import 'story_page.dart';

/// The feed: the edition cover, then one story per screen, then "you're caught up".
/// Swipe up for the next, down to go back, left to open the full story; tap to show or hide the controls;
/// long-press to save. The story you leave sinks back under the next one.
class StoryFeed extends StatefulWidget {
  const StoryFeed({
    super.key,
    required this.cards,
    required this.cover,
    required this.district,
    required this.tamil,
    required this.onOpen,
    required this.onTap,
    this.onIndex,
    this.onRefresh,
    this.onSave,
    this.topInset = 0,
  });
  final List<DeckCard> cards;
  final Widget cover;
  final String district;
  final bool tamil;
  final void Function(DeckCard) onOpen;
  final VoidCallback onTap;
  final void Function(int story)? onIndex; // -1 on the cover
  final VoidCallback? onRefresh;
  final void Function(DeckCard)? onSave;
  final double topInset;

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

  void toStart() => pc.animateToPage(0, duration: Duration(milliseconds: 300 + 20 * min(page, 20)), curve: Curves.easeInOutCubic);
  void next() => pc.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);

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
          itemCount: n + 2,
          onPageChanged: (i) {
            setState(() => page = i);
            widget.onIndex?.call(i - 1);
            i > n ? HapticFeedback.mediumImpact() : HapticFeedback.selectionClick();
          },
          itemBuilder: (_, i) => AnimatedBuilder(
            animation: pc,
            child: i == 0
                ? GestureDetector(onTap: next, child: widget.cover)
                : i > n
                    ? _caughtUp()
                    : _story(widget.cards[i - 1], i),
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
        onTap: widget.onTap,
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
          label: '${c.headline}. Swipe up for next, left to open, tap for controls.',
          child: StoryPage(c, key: ValueKey('page-${c.id}'), district: widget.district, tamil: widget.tamil,
              active: i == page, onOpen: () => widget.onOpen(c), topInset: widget.topInset),
        ),
      );

  Widget _caughtUp() {
    final t = widget.tamil;
    final local = widget.cards.where((c) => c.scope == 'local').length;
    final tn = widget.cards.where((c) => c.scope == 'tn').length;
    final far = widget.cards.length - local - tn;
    return Container(
      color: Brand.ink,
      padding: EdgeInsets.fromLTRB(24, widget.topInset + 40, 24, 32),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.check_circle, color: Brand.local, size: 44),
        const SizedBox(height: 16),
        Text(t ? 'அனைத்தும் படித்துவிட்டீர்கள்' : "You're caught up", style: Brand.headline(40, color: Colors.white, tamil: t)),
        const SizedBox(height: 10),
        Text(
          t
              ? '${widget.cards.length} செய்திகள்: ${widget.district} $local, தமிழ்நாடு $tn, இந்தியா & உலகம் $far.'
              : '${widget.cards.length} stories: $local from ${widget.district}, $tn from Tamil Nadu, $far from India and the world.',
          style: const TextStyle(color: Colors.white70, fontSize: 16, height: 1.45),
        ),
        const SizedBox(height: 6),
        Text(t ? 'புதிய செய்திகள் ஒவ்வொரு 15 நிமிடமும் வரும்.' : 'New stories land every 15 minutes.',
            style: const TextStyle(color: Colors.white54, fontSize: 14)),
        const Spacer(),
        Row(children: [
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Brand.paper, foregroundColor: Brand.ink, padding: const EdgeInsets.symmetric(vertical: 15)),
              onPressed: widget.onRefresh,
              child: Text(t ? 'புதியவற்றைப் பார்' : 'Check for new', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white38), padding: const EdgeInsets.symmetric(vertical: 15)),
              onPressed: toStart,
              child: Text(t ? 'மீண்டும் தொடங்கு' : 'Start again', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      ]),
    );
  }
}
