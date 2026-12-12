import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api.dart';
import '../theme.dart';

/// Framing colours: deliberately not any party's colours.
const supColor = Color(0xFF7A5CFF), neuColor = Color(0xFFB3ACA2), criColor = Color(0xFF0FA3A3);
Color stanceColor(String s) => s == 'supportive' ? supColor : s == 'critical' ? criColor : neuColor;
String stanceName(String s, bool ta) => switch (s) {
      'supportive' => ta ? 'ஆதரவாக' : 'Supportive',
      'critical' => ta ? 'விமர்சனமாக' : 'Critical',
      _ => ta ? 'செய்தி மட்டும்' : 'Just reporting',
    };

/// Hoax check chip: a fact-checker's verdict, or how many separate outlets report the story.
class CheckChip extends StatelessWidget {
  const CheckChip(this.check, {super.key, this.tamil = false, this.onDark = false});
  final Map<String, dynamic>? check;
  final bool tamil, onDark;

  @override
  Widget build(BuildContext context) {
    final c = check;
    if (c == null) return const SizedBox.shrink();
    final n = (c['outlets'] ?? 1) as int;
    final (String text, Color bg, Color fg) = switch (c['status']) {
      'false' => (tamil ? '✕ உண்மை சரிபார்ப்பில் பொய்' : '✕ Fact-checkers rate this false', const Color(0xFFFFE3DD), const Color(0xFFC2290E)),
      'misleading' => (tamil ? '! தவறாக வழிநடத்தும் என சரிபார்ப்பு' : '! Fact-checkers say misleading', const Color(0xFFFFF2CC), const Color(0xFF8A6400)),
      'related' => (tamil ? 'ⓘ இது தொடர்பான போலிப் பதிவு சரிபார்க்கப்பட்டது' : 'ⓘ Fact-check on a related viral post', const Color(0xFFE3ECFF), const Color(0xFF2A5BD7)),
      'desk' => (tamil ? '✎ ரிப்பிள் செய்திக் குழு' : '✎ Written by the Rypple desk', const Color(0xFFEDE8FF), const Color(0xFF5B3FD9)),
      'confirmed' => (tamil ? '✓ $n ஊடகங்கள் உறுதி' : '✓ $n outlets report the same', const Color(0xFFE2F4EA), const Color(0xFF1E9E5A)),
      _ => (tamil ? '! 1 மூலம் மட்டும்' : '! 1 source only, not yet confirmed', const Color(0xFFFFF2CC), const Color(0xFF8A6400)),
    };
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w800)),
    );
    if (c['url'] == null) return chip;
    return GestureDetector(onTap: () => launchUrl(Uri.parse(c['url']), mode: LaunchMode.externalApplication), child: chip);
  }
}

/// "How the reports tell it": each report's framing, judged from its own words, with the quote as evidence.
class FramingSection extends StatelessWidget {
  const FramingSection({super.key, required this.sources, required this.tamil, required this.onOutlet});
  final List<Map<String, dynamic>> sources;
  final bool tamil;
  final void Function(String outlet) onOutlet;

  @override
  Widget build(BuildContext context) {
    final count = {'supportive': 0, 'neutral': 0, 'critical': 0};
    for (final s in sources) {
      count[(s['stance'] ?? 'neutral') as String] = (count[(s['stance'] ?? 'neutral') as String] ?? 0) + 1;
    }
    final toward = sources.map((s) => s['toward']).whereType<String>().firstOrNull;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Brand.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (toward != null)
          Text('${tamil ? 'யாரைப் பற்றி' : 'Toward'}: $toward', style: const TextStyle(fontSize: 12, color: Brand.mute, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: SizedBox(height: 12, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final k in ['supportive', 'neutral', 'critical'])
              if (count[k]! > 0) Expanded(flex: count[k]!, child: ColoredBox(color: stanceColor(k))),
          ])),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 14, children: [
          for (final k in ['supportive', 'neutral', 'critical'])
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 9, height: 9, decoration: BoxDecoration(color: stanceColor(k), shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Text('${stanceName(k, tamil)} ${count[k]}', style: const TextStyle(fontSize: 12.5, color: Brand.mute, fontWeight: FontWeight.w600)),
            ]),
        ]),
        for (final s in sources) _row(context, s),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () => showMethod(context, tamil),
          child: Text(tamil ? 'எப்படி மதிப்பிடுகிறோம் →' : 'How we judge this →', style: const TextStyle(color: Brand.local, fontWeight: FontWeight.w800, fontSize: 13)),
        ),
      ]),
    );
  }

  Widget _row(BuildContext context, Map<String, dynamic> s) {
    final stance = (s['stance'] ?? 'neutral') as String;
    final name = (s['name'] as String).split(':').first;
    return InkWell(
      onTap: () => onOutlet(name),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: Brand.line))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(color: stanceColor(stance), borderRadius: BorderRadius.circular(99)),
              child: Text(stanceName(stance, tamil), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ]),
          if (s['evidence'] != null) ...[
            const SizedBox(height: 4),
            Text('“${s['evidence']}”', style: const TextStyle(fontSize: 13.5, fontStyle: FontStyle.italic, height: 1.35)),
          ],
          const SizedBox(height: 3),
          Text(
            [
              if (s['confidence'] != null) '${tamil ? 'நம்பகத்தன்மை' : 'Confidence'}: ${s['confidence']}',
              if (s['evidence'] != null) tamil ? 'செய்தியிலிருந்து அப்படியே' : 'words copied from the report',
              tamil ? 'ஊடக அறிக்கை அட்டை →' : 'report card →',
            ].join('  ·  '),
            style: const TextStyle(fontSize: 11.5, color: Brand.mute),
          ),
        ]),
      ),
    );
  }
}

/// The one rubric, shown wherever a judgement appears.
void showMethod(BuildContext context, bool tamil) => showModalBottomSheet(
      context: context,
      backgroundColor: Brand.ink,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('One rubric for every outlet', style: Brand.headline(30, color: Colors.white)),
            const SizedBox(height: 14),
            for (final (b, t) in const [
              ('Judge the words, not the name. ', 'The AI never sees which outlet wrote a report. Every report is judged the same way.'),
              ('Supportive ', 'favours a government or party: praise, their claims stated as fact, critics left out. Critical means blame, loaded words, or only critics quoted. Plain facts are "just reporting".'),
              ('Evidence or it doesn\'t count. ', 'Every supportive or critical call quotes the report word for word, and the quote is checked automatically. If it isn\'t really in the report, the call becomes "just reporting".'),
              ('Confidence is shown. ', 'Low-confidence calls are left out of report-card totals.'),
              ('No person edits a verdict. ', 'The same AI rubric runs on every report, and the method is published with dated changes.'),
              ('Hoax check. ', 'Stories are matched to published checks from independent fact-checkers (Alt News, Factly, Fact Crescendo, Newschecker, Vishvas News), and an AI confirms it is the same claim.'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: b, style: const TextStyle(color: Color(0xFFFFC700), fontWeight: FontWeight.w800)),
                  TextSpan(text: t),
                ]), style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.45)),
              ),
          ]),
        ),
      ),
    );

/// Media report card: one outlet's framing over time, from every report judged so far.
class MediaReportScreen extends StatefulWidget {
  const MediaReportScreen({super.key, required this.api, required this.outlet, required this.tamil});
  final Api api;
  final String outlet;
  final bool tamil;

  @override
  State<MediaReportScreen> createState() => _MediaReportScreenState();
}

class _MediaReportScreenState extends State<MediaReportScreen> {
  late final Future<Map<String, dynamic>> load = widget.api.media();
  String view = 'tn';
  bool get ta => widget.tamil;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Brand.paper,
        appBar: AppBar(backgroundColor: Brand.paper, title: Text(ta ? 'ஊடக அறிக்கை அட்டை' : 'Media report card', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
        body: FutureBuilder(
          future: load,
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final o = ((snap.data!['outlets'] ?? []) as List).cast<Map<String, dynamic>>().where((x) => x['name'] == widget.outlet).firstOrNull;
            if (o == null) return Center(child: Text(ta ? 'இன்னும் தரவு இல்லை' : 'Not enough reports judged yet. Check back soon.'));
            final c = (o[view] as Map).cast<String, dynamic>();
            final total = (c['supportive'] + c['neutral'] + c['critical']) as int;
            int pct(String k) => total == 0 ? 0 : ((c[k] as int) * 100 / total).round();
            final weeks = ((o['weeks'] ?? []) as List).cast<Map<String, dynamic>>();
            final examples = ((o['examples'] ?? []) as List).cast<Map<String, dynamic>>();
            return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
              Text(widget.outlet, style: Brand.headline(34)),
              const SizedBox(height: 10),
              Wrap(spacing: 6, children: [
                for (final (k, en, t) in const [('tn', 'TN government', 'தமிழக அரசு'), ('union', 'Union government', 'ஒன்றிய அரசு'), ('all', 'All', 'அனைத்தும்')])
                  ChoiceChip(
                    label: Text(ta ? t : en, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: view == k ? Brand.paper : Brand.ink)),
                    selected: view == k,
                    selectedColor: Brand.ink,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => view = k),
                  ),
              ]),
              const SizedBox(height: 14),
              if (total == 0)
                Text(ta ? 'இந்தப் பிரிவில் இன்னும் அறிக்கைகள் இல்லை.' : 'No reports about this yet.', style: const TextStyle(color: Brand.mute))
              else
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${pct('neutral')}%', style: Brand.headline(54).copyWith(height: 1)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(
                    '${ta ? 'செய்தி மட்டும்' : 'just reporting'}\n$total ${ta ? 'அறிக்கைகள்' : 'reports judged'} · ${stanceName('supportive', ta)} ${pct('supportive')}% · ${stanceName('critical', ta)} ${pct('critical')}%',
                    style: const TextStyle(fontSize: 13, color: Brand.mute))),
                ]),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Brand.line)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(ta ? 'வாரந்தோறும் எப்படிச் சொல்கிறது' : 'Framing week by week', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Brand.mute)),
                  const SizedBox(height: 10),
                  SizedBox(height: 170, child: CustomPaint(size: Size.infinite, painter: _Weeks(weeks, view))),
                  const SizedBox(height: 6),
                  Text(weeks.length < 3
                      ? (ta ? 'வாரங்கள் செல்லச் செல்ல இந்த வரைபடம் நிரம்பும்.' : 'This fills in as the weeks go by: judging started 12 Dec 2026.')
                      : (ta ? 'ஒவ்வொரு பட்டையும் ஒரு வாரம்.' : 'Each bar is one week.'),
                      style: const TextStyle(fontSize: 11.5, color: Brand.mute)),
                ]),
              ),
              const SizedBox(height: 16),
              if (examples.isNotEmpty) ...[
                Text(ta ? 'சமீபத்திய எடுத்துக்காட்டுகள்' : 'Recent examples', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Brand.mute)),
                for (final e in examples)
                  InkWell(
                    onTap: () => launchUrl(Uri.parse(e['url']), mode: LaunchMode.externalApplication),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('“${e['evidence']}”', style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 14, height: 1.35)),
                        const SizedBox(height: 4),
                        Text('${stanceName(e['stance'], ta)} · ${e['toward'] ?? ''} · ${e['headline']}',
                            maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: stanceColor(e['stance']), fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
              ],
              const SizedBox(height: 8),
              TextButton(onPressed: () => showMethod(context, ta), child: Text(ta ? 'எப்படி மதிப்பிடுகிறோம்' : 'How we judge')),
            ]);
          },
        ),
      );
}

/// Stacked weekly bars: supportive / just reporting / critical, as shares of that week's reports.
class _Weeks extends CustomPainter {
  _Weeks(this.weeks, this.view);
  final List<Map<String, dynamic>> weeks;
  final String view;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = Brand.line..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height), Offset(size.width, size.height), grid);
    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), grid..color = Brand.line.withValues(alpha: .5));
    final shown = weeks.length > 12 ? weeks.sublist(weeks.length - 12) : weeks;
    const slots = 12;
    final w = size.width / slots;
    for (var i = 0; i < shown.length; i++) {
      final c = (shown[i][view] as Map).cast<String, dynamic>();
      final total = (c['supportive'] + c['neutral'] + c['critical']) as int;
      if (total == 0) continue;
      var y = size.height;
      for (final k in ['supportive', 'neutral', 'critical']) {
        final h = size.height * (c[k] as int) / total;
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(i * w + w * .15, y - h, w * .7, h), const Radius.circular(3)),
          Paint()..color = stanceColor(k),
        );
        y -= h;
      }
    }
  }

  @override
  bool shouldRepaint(_Weeks old) => old.view != view || old.weeks != weeks;
}
