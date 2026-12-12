import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../theme.dart';
import 'trust.dart';

const stances = ['supportive', 'neutral', 'critical'];

/// "Mostly neutral", "mostly critical", or "mixed" when no framing has a clear majority.
String framingSummary(Map<String, int> c) {
  final total = c.values.fold(0, (a, b) => a + b);
  if (total == 0) return 'not judged yet';
  final top = stances.reduce((a, b) => (c[a] ?? 0) >= (c[b] ?? 0) ? a : b);
  if ((c[top] ?? 0) * 2 <= total) return 'mixed';
  return 'mostly $top';
}

/// The framing bar: supportive (violet) / neutral (grey) / critical (teal), as shares of the story's reports.
class FramingBar extends StatelessWidget {
  const FramingBar(this.counts, {super.key, this.height = 6});
  final Map<String, int> counts;
  final double height;

  @override
  Widget build(BuildContext context) {
    final total = counts.values.fold(0, (a, b) => a + b);
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: height,
        child: total == 0
            ? const ColoredBox(color: neuColor)
            : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, k) in stances.indexed)
                  if ((counts[k] ?? 0) > 0) ...[
                    if (i > 0 && stances.take(i).any((p) => (counts[p] ?? 0) > 0)) const SizedBox(width: 2),
                    Expanded(flex: counts[k]!, child: ColoredBox(color: stanceColor(k))),
                  ],
              ]),
      ),
    );
  }
}

/// Bar + "Framing: mostly neutral · 12 reports ›", tappable. Used on the feed and in the opened story.
class FramingLine extends StatelessWidget {
  const FramingLine(this.counts, {super.key, required this.onTap, this.dark = false});
  final Map<String, int> counts;
  final VoidCallback onTap;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final total = counts.values.fold(0, (a, b) => a + b);
    final fg = dark ? Colors.white.withValues(alpha: .85) : Brand.mute;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FramingBar(counts),
          const SizedBox(height: 7),
          Row(children: [
            Expanded(child: Text('Framing: ${framingSummary(counts)}', style: TextStyle(fontSize: 12.5, color: fg, fontWeight: FontWeight.w600))),
            Text('$total report${total == 1 ? '' : 's'} ›', style: TextStyle(fontSize: 12.5, color: fg, fontWeight: FontWeight.w700)),
          ]),
        ]),
      ),
    );
  }
}

/// Tap the bar: every report grouped by how it framed the story, with the quoted line and the AI's confidence.
void showFramingSheet(BuildContext context, {required Api api, required String cardId}) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .78,
        maxChildSize: .94,
        builder: (context, scroll) => FutureBuilder(
          future: api.card(cardId),
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final sources = ((snap.data!['sources'] ?? []) as List).cast<Map<String, dynamic>>();
            final counts = {for (final k in stances) k: 0};
            for (final s in sources) {
              final k = (s['stance'] ?? 'neutral') as String;
              counts[k] = (counts[k] ?? 0) + 1;
            }
            final toward = sources.map((s) => s['toward']).whereType<String>().firstOrNull;
            final blind = counts['critical']! > 0 && counts['supportive'] == 0
                ? 'No report framed this in the ${toward ?? 'government'}\'s favour.'
                : counts['supportive']! > 0 && counts['critical'] == 0
                    ? 'No report was critical of the ${toward ?? 'government'} on this.'
                    : null;
            return ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(22, 12, 22, 30), children: [
              Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Brand.line, borderRadius: BorderRadius.circular(9)))),
              const SizedBox(height: 18),
              Text('How ${sources.length} report${sources.length == 1 ? '' : 's'} framed it', style: Brand.headline(26)),
              const SizedBox(height: 8),
              Text(
                'AI reads each report\'s own words: supportive, neutral or critical toward ${toward ?? 'the government'}. '
                'Outlets aren\'t labelled; each report is judged on its own.',
                style: const TextStyle(fontSize: 14, height: 1.45, color: Brand.mute),
              ),
              const SizedBox(height: 16),
              FramingBar(counts, height: 8),
              for (final k in stances)
                if (counts[k]! > 0) ...[
                  const SizedBox(height: 18),
                  Row(children: [
                    Container(width: 10, height: 10, decoration: BoxDecoration(color: stanceColor(k), shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Text('${k[0].toUpperCase()}${k.substring(1)} · ${counts[k]}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  ]),
                  for (final s in sources.where((s) => (s['stance'] ?? 'neutral') == k))
                    InkWell(
                      onTap: () => launchUrl(Uri.parse(s['url']), mode: LaunchMode.externalApplication),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          SizedBox(width: 104, child: Text((s['name'] as String).split(':').first, style: Brand.outlet(size: 13))),
                          Expanded(child: Text(
                            s['evidence'] != null ? '“${s['evidence']}”' : 'Reports the facts without taking a side.',
                            style: TextStyle(fontSize: 13.5, height: 1.35, color: s['evidence'] != null ? Brand.ink : Brand.mute),
                          )),
                          if (s['confidence'] != null)
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: Text(_pct(s['confidence']), style: const TextStyle(fontSize: 12.5, color: Brand.mute, fontWeight: FontWeight.w700)),
                            ),
                        ]),
                      ),
                    ),
                ],
              const SizedBox(height: 6),
              const Text('Quote = the line behind the call · % = the AI\'s confidence · tap a report to read it',
                  style: TextStyle(fontSize: 12, color: Brand.mute)),
              if (blind != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: const Color(0xFFF2EEE7), borderRadius: BorderRadius.circular(14)),
                  child: Text.rich(TextSpan(children: [
                    const TextSpan(text: 'Blindspot: ', style: TextStyle(fontWeight: FontWeight.w800)),
                    TextSpan(text: blind),
                  ]), style: const TextStyle(fontSize: 14, height: 1.4)),
                ),
              ],
              const SizedBox(height: 18),
              Center(child: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MediaIndexScreen(api: api))),
                child: const Text('Outlet history → Media report card ›', style: TextStyle(fontWeight: FontWeight.w800, color: Brand.ink)),
              )),
              Center(child: TextButton(onPressed: () => showMethod(context, false), child: const Text('How we judge'))),
            ]);
          },
        ),
      ),
    );

String _pct(dynamic c) {
  final v = c is num ? c.toDouble() : double.tryParse('$c');
  if (v == null) return '$c';
  return '${(v <= 1 ? v * 100 : v).round()}%';
}

/// Every outlet's framing so far, one bar each. Tap one for its report card over time.
class MediaIndexScreen extends StatelessWidget {
  const MediaIndexScreen({super.key, required this.api});
  final Api api;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Brand.paper,
        appBar: AppBar(backgroundColor: Brand.paper, title: const Text('Media report card', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
        body: FutureBuilder(
          future: api.media(),
          builder: (context, snap) {
            if (snap.hasError) return const Center(child: Text('Couldn\'t load the report card.'));
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final outlets = ((snap.data!['outlets'] ?? []) as List).cast<Map<String, dynamic>>()
              ..sort((a, b) => _total(b['all']).compareTo(_total(a['all'])));
            return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 30), children: [
              const Text('How each outlet\'s reports framed the government, judged report by report from their own words.',
                  style: TextStyle(fontSize: 14, color: Brand.mute, height: 1.45)),
              const SizedBox(height: 8),
              for (final o in outlets)
                InkWell(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MediaReportScreen(api: api, outlet: o['name'], tamil: false))),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(o['name'], style: Brand.outlet(size: 17))),
                        Text('${_total(o['all'])} reports ›', style: const TextStyle(fontSize: 12.5, color: Brand.mute, fontWeight: FontWeight.w700)),
                      ]),
                      const SizedBox(height: 8),
                      FramingBar({for (final k in stances) k: ((o['all'] as Map)[k] as num? ?? 0).toInt()}, height: 7),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      );

  static int _total(dynamic m) => m is Map ? stances.fold(0, (a, k) => a + ((m[k] as num?) ?? 0).toInt()) : 0;
}
