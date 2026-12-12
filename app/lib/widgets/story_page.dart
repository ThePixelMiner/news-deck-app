import 'package:flutter/material.dart';
import '../models.dart';
import '../theme.dart';
import 'cards.dart';
import 'framing.dart';
import 'trust.dart';
import 'video_player.dart';

/// One story, one template (Inshorts-style): photo on top, headline, ~60 words, source line,
/// and a dark footer with why it matters here (or where to read the full report). Every story looks the same.
class StoryPage extends StatelessWidget {
  const StoryPage(this.card, {super.key, required this.active, required this.onOpen, required this.onFraming, this.top = 0, this.bottom = 0, this.district = ''});
  final DeckCard card;
  final bool active;
  final VoidCallback onOpen, onFraming;
  final double top, bottom;
  final String district;

  bool get _video => card.video?['id'] != null;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.white,
        child: LayoutBuilder(builder: (context, box) {
          final photoH = (box.maxHeight - top) * .40;
          final flagged = card.check?['status'] == 'false' || card.check?['status'] == 'misleading';
          final outlet = (card.outlet ?? 'News').split(':').first;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: top),
            SizedBox(
              height: photoH,
              child: Stack(fit: StackFit.expand, children: [
                ColoredBox(color: Brand.line, child: SlowZoom(active: active, child: CardPhoto(
                    _video ? 'https://i.ytimg.com/vi/${card.video!['id']}/hqdefault.jpg' : card.imageUrl, card.scope))),
                if (_video)
                  Center(child: GestureDetector(
                    onTap: () => VideoScreen.open(context, videoId: card.video!['id'] as String, headline: card.headline,
                        channel: (card.video!['channel'] ?? 'News channel') as String, onReadStory: onOpen),
                    child: Container(
                      width: 58, height: 58,
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: .5), shape: BoxShape.circle),
                      child: const Icon(Icons.play_arrow_rounded, size: 38, color: Colors.white),
                    ),
                  )),
                if (card.layout == 'developing')
                  Positioned(left: 14, top: 12, child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xFFD7263D), borderRadius: BorderRadius.circular(5)),
                    child: const Text('● LIVE', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                  )),
                if (card.imageCredit != null)
                  Positioned(right: 8, bottom: 6, child: Text(card.imageCredit!, style: const TextStyle(color: Colors.white70, fontSize: 9.5, shadows: [Shadow(blurRadius: 4)]))),
              ]),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (flagged) Padding(padding: const EdgeInsets.only(bottom: 8), child: CheckChip(card.check)),
                  Text(card.headline, maxLines: 3, overflow: TextOverflow.ellipsis, style: Brand.headline(card.headline.length > 70 ? 24 : 26)),
                  const SizedBox(height: 10),
                  Expanded(child: LayoutBuilder(builder: (context, b) {
                    const size = 15.5, lh = 1.55;
                    final lines = (b.maxHeight / (size * lh * MediaQuery.textScalerOf(context).scale(1))).floor();
                    return Text(card.summary ?? '', maxLines: lines < 1 ? 1 : lines, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: size, height: lh, color: Color(0xFF3A3732)));
                  })),
                  const SizedBox(height: 8),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onFraming,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(children: [
                        Flexible(child: Text(
                          '$outlet · ${card.sourceCount == 1 ? '1 source' : '${card.sourceCount} sources'} · ${ago(card.createdAt)}',
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, color: Brand.mute, fontWeight: FontWeight.w600),
                        )),
                        const SizedBox(width: 10),
                        SizedBox(width: 44, child: FramingBar(card.framing, height: 4)),
                        const SizedBox(width: 6),
                        Text(framingSummary(card.framing).replaceFirst('mostly ', ''), style: const TextStyle(fontSize: 11.5, color: Brand.mute)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 8),
                ]),
              ),
            ),
            GestureDetector(
              onTap: onOpen,
              child: Container(
                color: Brand.ink,
                padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + bottom),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(card.whyHere != null ? 'Why it matters ${card.scope == 'local' && district.isNotEmpty ? 'in $district' : 'here'}' : 'Tap for the full story',
                      style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(card.whyHere ?? 'Sources, how each report framed it, and the original at $outlet',
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.white.withValues(alpha: .78), fontSize: 12.5, height: 1.4)),
                ]),
              ),
            ),
          ]);
        }),
      );
}

String ago(DateTime t) {
  final m = DateTime.now().difference(t).inMinutes;
  if (m < 1) return 'just now';
  if (m < 60) return '$m min ago';
  if (m < 60 * 24) return '${m ~/ 60} hr ago';
  return '${m ~/ (60 * 24)} d ago';
}
