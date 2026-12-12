import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/cards.dart';
import '../widgets/framing.dart';
import '../widgets/story_page.dart' show ago;
import '../widgets/video_player.dart';
import '../widgets/trust.dart';

/// The opened story: photo, source line, headline, "in 30 seconds", why it matters here, the framing bar,
/// then video, timeline, two sides, the original reports and how the card was made. Pull down or ‹ to go back.
class OpenedCard extends StatelessWidget {
  const OpenedCard({super.key, required this.api, required this.cardId, required this.district, required this.tamil, this.deckCard});
  final Api api;
  /// The deck's copy of this card: its photo and credit are newer than the card file's when a photo was found later.
  final DeckCard? deckCard;
  final String cardId, district;
  final bool tamil;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Brand.paper,
        body: FutureBuilder(
          future: api.card(cardId),
          builder: (context, snap) {
            if (snap.hasError) return Center(child: TextButton(onPressed: () => Navigator.pop(context), child: const Text("Couldn't open this story. Go back")));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final d = snap.data!;
            final c = d['card'] as Map<String, dynamic>;
            final sources = (d['sources'] as List).cast<Map<String, dynamic>>();
            final checks = (c['checks'] ?? {}) as Map;
            final credit = deckCard?.imageCredit ?? c['image_credit'] as String?;
            final headline = (tamil ? c['headline_ta'] : c['headline_en']) as String;
            final summary = (tamil ? c['summary_ta'] : c['summary_en']) as String? ?? '';
            final counts = {for (final k in stances) k: 0};
            for (final s in sources) {
              final k = (s['stance'] ?? 'neutral') as String;
              counts[k] = (counts[k] ?? 0) + 1;
            }
            final toward = sources.map((s) => s['toward']).whereType<String>().firstOrNull;
            final outlets = sources.map((s) => (s['name'] as String).split(':').first).toList();
            final more = sources.length - 1;
            // "In 30 seconds": the card's three steps when it has them, otherwise the summary's sentences.
            final points = (deckCard?.steps?.where((s) => s.trim().isNotEmpty).toList() ?? const <String>[]).isNotEmpty
                ? deckCard!.steps!
                : summary.split(RegExp(r'(?<=[.!?])\s+')).where((s) => s.trim().length > 3).take(3).toList();
            var closing = false;
            return NotificationListener<ScrollUpdateNotification>(
              // Pull down past the top to close and go back to the feed.
              onNotification: (n) {
                if (!closing && n.dragDetails != null && n.metrics.pixels < -70) {
                  closing = true;
                  Navigator.of(context).maybePop();
                }
                return false;
              },
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                slivers: [
                  SliverAppBar(
                    expandedHeight: 270,
                    pinned: true,
                    backgroundColor: Brand.paper,
                    surfaceTintColor: Brand.paper,
                    automaticallyImplyLeading: false,
                    leading: Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: IconButton.filled(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.chevron_left, size: 24),
                        style: IconButton.styleFrom(backgroundColor: Colors.black.withValues(alpha: .45), foregroundColor: Colors.white),
                      ),
                    ),
                    actions: [
                      IconButton.filled(
                        tooltip: 'Share',
                        onPressed: () => SharePlus.instance.share(ShareParams(text: '$headline\n${sources.isNotEmpty ? sources.first['url'] : ''}')),
                        icon: const Icon(Icons.ios_share, size: 20),
                        style: IconButton.styleFrom(backgroundColor: Colors.black.withValues(alpha: .45), foregroundColor: Colors.white),
                      ),
                      const SizedBox(width: 10),
                    ],
                    flexibleSpace: FlexibleSpaceBar(background: Stack(fit: StackFit.expand, children: [
                      CardPhoto(deckCard?.imageUrl ?? c['image_url'], c['scope']),
                      if (credit != null)
                        Positioned(right: 8, bottom: 6, child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
                          child: Text(credit, style: const TextStyle(color: Colors.white, fontSize: 10)),
                        )),
                    ])),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 44),
                    sliver: SliverList.list(children: [
                      Row(children: [
                        Flexible(child: Text((outlets.firstOrNull ?? 'News').toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: Brand.outlet(size: 13))),
                        if (more > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: Brand.ink, borderRadius: BorderRadius.circular(99)),
                            child: Text('+$more source${more == 1 ? '' : 's'}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                          ),
                        ],
                        if (deckCard != null) ...[
                          const SizedBox(width: 8),
                          Text('· ${ago(deckCard!.createdAt)}', style: const TextStyle(color: Brand.mute, fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ],
                      ]),
                      const SizedBox(height: 12),
                      Text(headline, style: Brand.headline(32, tamil: tamil)),
                      if (deckCard?.check != null && deckCard!.check!['status'] != 'confirmed') ...[
                        const SizedBox(height: 10),
                        Align(alignment: Alignment.centerLeft, child: CheckChip(deckCard?.check, tamil: tamil)),
                      ],
                      if (points.isNotEmpty) ...[
                        const SizedBox(height: 22),
                        Text('IN 30 SECONDS', style: Brand.label()),
                        const SizedBox(height: 10),
                        for (final p in points)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Container(margin: const EdgeInsets.only(top: 8, right: 12), width: 6, height: 6, decoration: const BoxDecoration(color: Brand.ink, shape: BoxShape.circle)),
                              Expanded(child: Text(p.trim(), style: const TextStyle(fontSize: 16, height: 1.5))),
                            ]),
                          ),
                      ],
                      if (deckCard?.whyHere != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(color: Brand.ink, borderRadius: BorderRadius.circular(18)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('WHY IT MATTERS ${c['scope'] == 'local' ? 'IN ${district.toUpperCase()}' : 'HERE'}', style: Brand.label(color: const Color(0xFFF2C14E))),
                            const SizedBox(height: 8),
                            Text(deckCard!.whyHere!, style: const TextStyle(color: Colors.white, fontSize: 15.5, height: 1.5)),
                          ]),
                        ),
                      ],
                      const SizedBox(height: 26),
                      Text('FRAMING TOWARD ${(toward ?? 'govt').toUpperCase()}', style: Brand.label()),
                      const SizedBox(height: 10),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => showFramingSheet(context, api: api, cardId: cardId),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          FramingBar(counts, height: 8),
                          const SizedBox(height: 8),
                          Row(children: [
                            Text('${counts['supportive']} supportive', style: const TextStyle(fontSize: 12.5, color: supColor, fontWeight: FontWeight.w700)),
                            const Spacer(),
                            Text('${counts['neutral']} neutral', style: const TextStyle(fontSize: 12.5, color: Brand.mute, fontWeight: FontWeight.w700)),
                            const Spacer(),
                            Text('${counts['critical']} critical', style: const TextStyle(fontSize: 12.5, color: criColor, fontWeight: FontWeight.w700)),
                          ]),
                          const SizedBox(height: 8),
                          const Text('See how each report framed it ›', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                        ]),
                      ),
                      if (deckCard?.video != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 26),
                          child: ClipRRect(borderRadius: BorderRadius.circular(16), child: NewsVideo(deckCard!.video!['id'] as String, autoPlay: false)),
                        ),
                      if (deckCard?.timeline != null && deckCard!.timeline!.length >= 2)
                        _section('SO FAR', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          for (final e in deckCard!.timeline!)
                            Padding(padding: const EdgeInsets.only(bottom: 8), child: Text.rich(TextSpan(children: [
                              TextSpan(text: '${e.time}  ', style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.mute)),
                              TextSpan(text: e.text),
                            ]), style: const TextStyle(fontSize: 14.5, height: 1.4))),
                        ])),
                      if (c['style'] == 'sides')
                        _section('TWO SIDES', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Ruling side: ${c['side_govt']}', style: const TextStyle(fontSize: 15, height: 1.45)),
                          const SizedBox(height: 8),
                          Text('Opposition: ${c['side_opp']}', style: const TextStyle(fontSize: 15, height: 1.45)),
                          if (c['record_shows'] != null) ...[
                            const SizedBox(height: 8),
                            Text('The record shows: ${c['record_shows']}', style: const TextStyle(fontSize: 15, height: 1.45, color: Brand.mute)),
                          ],
                        ])),
                      _section('READ THE ORIGINAL REPORTS', Column(children: [
                        for (final s in sources)
                          InkWell(
                            onTap: () => launchUrl(Uri.parse(s['url']), mode: LaunchMode.externalApplication),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(children: [
                                Container(width: 8, height: 8, decoration: BoxDecoration(color: stanceColor((s['stance'] ?? 'neutral') as String), shape: BoxShape.circle)),
                                const SizedBox(width: 12),
                                Expanded(child: Text((s['name'] as String), style: Brand.outlet(size: 15))),
                                Text(s['kind'] == 'govt' ? 'Govt release' : 'Report', style: const TextStyle(color: Brand.mute, fontSize: 12.5)),
                                const SizedBox(width: 6),
                                const Icon(Icons.north_east, size: 16, color: Brand.mute),
                              ]),
                            ),
                          ),
                      ])),
                      _section('HOW THIS WAS MADE', Text(
                        (sources.map((s) => s['name']).toSet().length < 2
                            ? 'Written by AI from one report, then checked against it. Only one outlet has reported this so far; '
                              'it is rewritten when a second outlet confirms it. '
                            : 'Written by AI from ${sources.length} reports, then checked: '
                              '${checks['facts_two_sources'] == true ? 'every fact is in at least two sources' : 'facts checked'}. ') +
                        '${checks['quotes_match'] == true ? 'Quotes match the originals' : 'Quotes checked'}. '
                        '${c['approved_by'] != null ? 'Approved by an editor.' : 'No editor needed for this one.'}',
                        style: const TextStyle(color: Brand.mute, fontSize: 13.5, height: 1.45),
                      )),
                    ]),
                  ),
                ],
              ),
            );
          },
        ),
      );

  Widget _section(String title, Widget child) => Container(
        margin: const EdgeInsets.only(top: 28),
        padding: const EdgeInsets.only(top: 16),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: Brand.line, width: 1))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Brand.label()),
          const SizedBox(height: 10),
          child,
        ]),
      );
}
