import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/cards.dart';
import '../widgets/video_player.dart';
import '../widgets/trust.dart';

/// The one opened-card layout: summary, two sides (politics), who's covering it, poll, sources, how it was made.
/// Pull down (or tap ×) to close.
class OpenedCard extends StatelessWidget {
  const OpenedCard({super.key, required this.api, required this.cardId, required this.district, required this.tamil, this.deckCard});
  final Api api;
  /// The deck's copy of this card: its photo and credit are newer than the card file's when a photo was found later.
  final DeckCard? deckCard;
  final String cardId, district;
  final bool tamil;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: FutureBuilder(
          future: api.card(cardId),
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final d = snap.data!;
            final c = d['card'] as Map<String, dynamic>;
            final sources = (d['sources'] as List).cast<Map<String, dynamic>>();
            final checks = (c['checks'] ?? {}) as Map;
            final credit = deckCard?.imageCredit ?? c['image_credit'] as String?;
            var closing = false;
            return NotificationListener<ScrollUpdateNotification>(
              // Pull down past the top to close and go back to the deck.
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
                  expandedHeight: 250,
                  pinned: true,
                  backgroundColor: Brand.paper,
                  automaticallyImplyLeading: false,
                  actions: [
                    IconButton.filled(
                      tooltip: 'Share',
                      onPressed: () => SharePlus.instance.share(ShareParams(
                          text: '${tamil ? c['headline_ta'] : c['headline_en']}\n${sources.isNotEmpty ? sources.first['url'] : ''}')),
                      icon: const Icon(Icons.ios_share, size: 20),
                      style: IconButton.styleFrom(backgroundColor: Brand.paper, foregroundColor: Brand.ink),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close), style: IconButton.styleFrom(backgroundColor: Brand.paper, foregroundColor: Brand.ink)),
                    const SizedBox(width: 8),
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
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
                  sliver: SliverList.list(children: [
                    Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      ScopeBadge(c['scope'], district: district, tamil: tamil, dark: true),
                      CheckChip(deckCard?.check, tamil: tamil),
                    ]),
                    const SizedBox(height: 10),
                    Text(tamil ? c['headline_ta'] : c['headline_en'], style: Brand.headline(32, tamil: tamil)),
                    const SizedBox(height: 10),
                    Text(tamil ? c['summary_ta'] : c['summary_en'], style: const TextStyle(fontSize: 16.5, height: 1.55)),
                    if (deckCard?.whyHere != null)
                      _section(tamil ? 'இங்கே ஏன் முக்கியம்' : 'Why it matters here', Text(deckCard!.whyHere!, style: const TextStyle(fontSize: 15.5, height: 1.5))),
                    if (deckCard?.timeline != null && deckCard!.timeline!.length >= 2)
                      _section(tamil ? 'இதுவரை' : 'So far', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (final e in deckCard!.timeline!)
                          Padding(padding: const EdgeInsets.only(bottom: 8), child: Text.rich(TextSpan(children: [
                            TextSpan(text: '${e.time}  ', style: const TextStyle(fontWeight: FontWeight.w800, color: Brand.mute)),
                            TextSpan(text: e.text),
                          ]), style: const TextStyle(fontSize: 14.5, height: 1.4))),
                      ])),
                    if (deckCard?.video != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: ClipRRect(borderRadius: BorderRadius.circular(16), child: NewsVideo(deckCard!.video!['id'] as String, autoPlay: false)),
                      ),
                    if (c['style'] == 'sides')
                      _section('Two sides', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Government: ${c['side_govt']}'),
                        const SizedBox(height: 8),
                        Text('Opposition: ${c['side_opp']}'),
                        const SizedBox(height: 8),
                        Text('Record shows: ${c['record_shows']}'),
                      ])),
                    _section(tamil ? 'செய்திகள் எப்படிச் சொல்கின்றன' : 'How the reports tell it', FramingSection(
                      sources: sources,
                      tamil: tamil,
                      onOutlet: (o) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MediaReportScreen(api: api, outlet: o, tamil: tamil))),
                    )),
                    _section(tamil ? 'மூலங்கள் · முழு செய்தியைப் படிக்க' : 'Sources · read the full report', Column(children: [
                      for (final s in sources)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Material(
                            color: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Brand.line)),
                            child: ListTile(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              leading: CircleAvatar(
                                backgroundColor: Brand.ink,
                                child: Text((s['name'] as String).substring(0, 1), style: const TextStyle(color: Brand.paper, fontWeight: FontWeight.w800)),
                              ),
                              title: Text((s['name'] as String), style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text(s['kind'] == 'govt' ? 'Government release' : 'Original report'),
                              trailing: const Icon(Icons.north_east, size: 18),
                              onTap: () => launchUrl(Uri.parse(s['url']), mode: LaunchMode.externalApplication),
                            ),
                          ),
                        ),
                    ])),
                    _section('How this was made', Text(
                      (sources.map((s) => s['name']).toSet().length < 2
                          ? 'Written by AI from one report, then checked against it. Only one outlet has reported this so far; '
                            'the card is rewritten when a second outlet confirms it. '
                          : 'Written by AI from ${sources.length} reports, then checked: '
                            '${checks['facts_two_sources'] == true ? 'every fact is in at least two sources' : 'facts checked'}. ') +
                      '${checks['quotes_match'] == true ? 'Quotes match the originals' : 'Quotes checked'}. '
                      '${c['approved_by'] != null ? 'Approved by an editor.' : 'No editor needed for this one.'}',
                      style: const TextStyle(color: Brand.mute, fontSize: 13.5),
                    )),
                  ]),
                ),
              ]),
            );
          },
        ),
      );

  Widget _section(String title, Widget child) => Container(
        margin: const EdgeInsets.only(top: 24),
        padding: const EdgeInsets.only(top: 16),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: Brand.ink, width: 1.5))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 10),
          child,
        ]),
      );

  // Sides are never party colours: near government = ink, neutral = grey, near opposition = white.
}
