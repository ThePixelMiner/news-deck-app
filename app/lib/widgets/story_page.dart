import 'package:flutter/material.dart';
import '../models.dart';
import '../theme.dart';
import 'cards.dart';
import 'framing.dart';
import 'trust.dart';
import 'video_player.dart';

/// One story, one screen. The photo fills it; the story sits at the bottom on a soft shade:
/// outlet, headline, one line of summary, and the framing bar. Politics gets the two-sides layout.
/// [top] leaves room for the masthead overlay, [bottom] for the pill bar.
class StoryPage extends StatelessWidget {
  const StoryPage(this.card, {super.key, required this.active, required this.onOpen, required this.onFraming, this.top = 0, this.bottom = 0});
  final DeckCard card;
  final bool active;
  final VoidCallback onOpen, onFraming;
  final double top, bottom;

  bool get _video => card.video?['id'] != null;
  bool get _sides => card.layout == 'sides' && card.sideGovt != null && card.sideOpp != null;

  @override
  Widget build(BuildContext context) => _sides ? _twoSides(context) : _photo(context);

  Widget _photo(BuildContext context) {
    final photo = _video ? 'https://i.ytimg.com/vi/${card.video!['id']}/hqdefault.jpg' : card.imageUrl;
    final flagged = card.check?['status'] == 'false' || card.check?['status'] == 'misleading';
    return Stack(fit: StackFit.expand, children: [
      ColoredBox(color: Brand.ink, child: SlowZoom(active: active, child: CardPhoto(photo, card.scope))),
      // Dark at the top for the masthead, clear in the middle, dark at the bottom for the story.
      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        stops: [0, .34, .5, .78],
        colors: [Color(0xB0000000), Color(0x22000000), Color(0x33000000), Color(0xEE0A0A0A)],
      ))),
      if (_video)
        Center(child: GestureDetector(
          onTap: () => VideoScreen.open(context, videoId: card.video!['id'] as String, headline: card.headline,
              channel: (card.video!['channel'] ?? 'News channel') as String, onReadStory: onOpen),
          child: Container(
            width: 64, height: 64,
            decoration: BoxDecoration(color: Colors.black.withValues(alpha: .45), shape: BoxShape.circle, border: Border.all(color: Colors.white70, width: 1.5)),
            child: const Icon(Icons.play_arrow_rounded, size: 40, color: Colors.white),
          ),
        )),
      Positioned(
        left: 20, right: 20, bottom: bottom + 14,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          if (flagged) Padding(padding: const EdgeInsets.only(bottom: 10), child: CheckChip(card.check)),
          if (card.layout == 'developing')
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(color: const Color(0xFFD7263D), borderRadius: BorderRadius.circular(6)),
              child: const Text('● LIVE', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: .8)),
            ),
          _sourceLine(dark: true),
          const SizedBox(height: 10),
          if (card.layout == 'number' && card.bigNumber != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: CountUp(card.bigNumber!, active: active, style: Brand.serif(64, color: Colors.white)),
            ),
          if (card.layout == 'quote' && card.quote != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text('“${card.quote}”', maxLines: 3, overflow: TextOverflow.ellipsis, style: Brand.serif(22, color: Colors.white).copyWith(height: 1.25)),
            ),
          GestureDetector(
            onTap: onOpen,
            child: Text(card.headline, maxLines: 4, overflow: TextOverflow.ellipsis,
                style: Brand.headline(card.headline.length > 80 ? 28 : 32, color: Colors.white)),
          ),
          if ((card.summary ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(card.summary!, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, height: 1.45, color: Colors.white.withValues(alpha: .82))),
          ],
          const SizedBox(height: 14),
          FramingLine(card.framing, dark: true, onTap: onFraming),
        ]),
      ),
    ]);
  }

  /// Outlet nameplate, "+N sources" pill, time.
  Widget _sourceLine({required bool dark}) {
    final fg = dark ? Colors.white : Brand.ink;
    final more = card.sourceCount - 1;
    return Row(children: [
      Flexible(child: Text((card.outlet ?? 'News').split(':').first.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: Brand.outlet(color: fg))),
      if (more > 0) ...[
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(color: dark ? Colors.white.withValues(alpha: .2) : Brand.ink, borderRadius: BorderRadius.circular(99)),
          child: Text('+$more source${more == 1 ? '' : 's'}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
        ),
      ],
      const SizedBox(width: 8),
      Text('· ${ago(card.createdAt)}', style: TextStyle(color: fg.withValues(alpha: .7), fontSize: 12, fontWeight: FontWeight.w600)),
    ]);
  }

  /// Politics: what each side says, the framing bar, and nothing else shouting.
  Widget _twoSides(BuildContext context) => GestureDetector(
        onTap: onOpen,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            flex: 11,
            child: Container(
              color: const Color(0xFF1E1A3A),
              padding: EdgeInsets.fromLTRB(22, top + 14, 22, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${card.topic == 'politics' ? 'POLITICS' : card.topic.toUpperCase()} · ${card.sourceCount} SOURCES', style: Brand.label(color: const Color(0xFFB9AEFF))),
                const SizedBox(height: 8),
                Text(card.headline, maxLines: 3, overflow: TextOverflow.ellipsis, style: Brand.headline(28, color: Colors.white)),
                const SizedBox(height: 14),
                Text('RULING SIDE SAYS', style: Brand.label(color: const Color(0xFFB9AEFF))),
                const SizedBox(height: 5),
                Flexible(child: Text('“${card.sideGovt}”', overflow: TextOverflow.fade,
                    style: const TextStyle(color: Colors.white, fontSize: 15.5, height: 1.45))),
              ]),
            ),
          ),
          Expanded(
            flex: 9,
            child: Container(
              color: Brand.paper,
              padding: EdgeInsets.fromLTRB(22, 18, 22, bottom + 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('OPPOSITION SAYS', style: Brand.label(color: criColor)),
                const SizedBox(height: 5),
                Flexible(child: Text('“${card.sideOpp}”', overflow: TextOverflow.fade, style: const TextStyle(fontSize: 15.5, height: 1.45))),
                if (card.recordShows != null) ...[
                  const SizedBox(height: 10),
                  Text('THE RECORD SHOWS', style: Brand.label()),
                  const SizedBox(height: 4),
                  Text(card.recordShows!, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.4, color: Brand.mute)),
                ],
                const Spacer(),
                FramingLine(card.framing, onTap: onFraming),
              ]),
            ),
          ),
        ]),
      );
}

String ago(DateTime t) {
  final m = DateTime.now().difference(t).inMinutes;
  if (m < 1) return 'just now';
  if (m < 60) return '$m min ago';
  if (m < 60 * 24) return '${m ~/ 60} hr ago';
  return '${m ~/ (60 * 24)} d ago';
}
