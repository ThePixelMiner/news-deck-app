import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'video_player.dart';
import 'trust.dart';
import '../models.dart';
import '../theme.dart';

/// Small pill with the scope's shape: red dot, yellow half-sun, violet square, blue ring, ink/white halves.
class ScopeBadge extends StatelessWidget {
  const ScopeBadge(this.scope, {super.key, this.district = '', this.tamil = false, this.dark = false});
  final String scope, district;
  final bool tamil, dark;

  @override
  Widget build(BuildContext context) => Container(
        height: 28,
        padding: const EdgeInsets.only(left: 9, right: 11),
        decoration: BoxDecoration(color: dark ? Brand.ink : Brand.paper, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          CustomPaint(size: const Size(13, 13), painter: ScopeShape(scope)),
          const SizedBox(width: 7),
          Text(scopeName(scope, district: district, tamil: tamil),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: dark ? Brand.paper : Brand.ink)),
        ]),
      );
}

class ScopeShape extends CustomPainter {
  ScopeShape(this.scope);
  final String scope;

  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2, ctr = Offset(r, r);
    final fill = Paint()..color = Brand.scope(scope);
    switch (scope) {
      case 'local':
        c.drawCircle(ctr, r, fill);
      case 'tn':
        c.drawArc(Rect.fromCircle(center: Offset(r, s.height * .8), radius: r), 3.1416, 3.1416, true, fill);
      case 'india':
        c.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(2)), fill);
      case 'world':
        c.drawCircle(ctr, r - 1.5, Paint()..color = Brand.world..style = PaintingStyle.stroke..strokeWidth = 3);
      default:
        c.drawCircle(ctr, r, Paint()..color = Colors.white);
        c.drawArc(Rect.fromCircle(center: ctr, radius: r), 1.5708, 3.1416, true, Paint()..color = Brand.ink);
        c.drawCircle(ctr, r - .75, Paint()..color = Brand.ink..style = PaintingStyle.stroke..strokeWidth = 1.5);
    }
  }

  @override
  bool shouldRepaint(ScopeShape old) => old.scope != scope;
}

/// One card face. The layout follows the story: photo, magazine, explainer, quote, developing (live),
/// video, number, or two sides. [active] is true for the top card of the deck: only it moves
/// (slow photo zoom, number count-up, step-through).
class CardFace extends StatefulWidget {
  const CardFace(this.card, {super.key, required this.district, required this.tamil, this.active = false, this.onOpen});
  final DeckCard card;
  final String district;
  final bool tamil;
  final bool active;
  final VoidCallback? onOpen;

  @override
  State<CardFace> createState() => _CardFaceState();
}

class _CardFaceState extends State<CardFace> {
  int step = 0; // explainer: which of What / Why / Next is showing

  DeckCard get card => widget.card;
  bool get tamil => widget.tamil;
  String get district => widget.district;
  String t(String en, String ta) => tamil ? ta : en;

  // Long headlines (Tamil runs long) step down in size so they never crowd the card.
  double _size(double base) {
    final n = card.headline.length;
    return n > 90 ? base * .72 : n > 65 ? base * .82 : n > 45 ? base * .92 : base;
  }

  String get meta => [
        if (card.outlet != null) card.outlet!.split(':').first,
        _ago(card.createdAt),
        card.sourceCount == 1 ? t('1 source only', '1 மூலம் மட்டும்') : t('${card.sourceCount} sources', '${card.sourceCount} மூலங்கள்'),
      ].join('  ·  ');

  Widget get photo => SlowZoom(active: widget.active, child: CardPhoto(card.imageUrl, card.scope));

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(fit: StackFit.expand, children: [_layout(), if (_flagged) Positioned(top: 14, right: 14, child: CheckChip(card.check, tamil: tamil))]),
      );

  // A story fact-checkers flagged wears its chip on the card itself, never just inside.
  bool get _flagged => card.check?['status'] == 'false' || card.check?['status'] == 'misleading';

  Widget _layout() => ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: switch (card.layout) {
          'number' => _number(),
          'sides' => _sides(),
          'magazine' => _magazine(),
          'explainer' when (card.steps?.length ?? 0) == 3 => _explainer(),
          'quote' when card.quote != null => _quote(),
          'developing' when (card.timeline?.length ?? 0) >= 2 => _developing(),
          'video' when card.video != null => _video(),
          _ => _photo(),
        },
      );

  static const _shade = DecoratedBox(
      decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [.45, .8], colors: [Colors.transparent, Color(0xDD0A0A0A)])));

  // 1. Full-bleed photo: the everyday card.
  Widget _photo() => Stack(fit: StackFit.expand, children: [
        photo,
        _shade,
        Positioned(left: 20, right: 20, bottom: 20, child: _text(Colors.white)),
      ]);

  // 2. Magazine: photo on top, paper panel with the headline and why it matters here.
  Widget _magazine() => ColoredBox(
        color: Brand.paper,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(flex: 9, child: photo),
          Container(height: 3, color: Brand.local),
          Expanded(
            flex: 11,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ScopeBadge(card.scope, district: district, tamil: tamil, dark: true),
                const SizedBox(height: 8),
                Text(card.headline, maxLines: 3, overflow: TextOverflow.ellipsis, style: Brand.headline(_size(tamil ? 22 : 27), tamil: tamil)),
                const SizedBox(height: 10),
                if (card.whyHere != null)
                  Flexible(child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Brand.line)),
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: t('Why it matters here: ', 'இங்கே ஏன் முக்கியம்: '), style: const TextStyle(color: Brand.local, fontWeight: FontWeight.w800)),
                        TextSpan(text: card.whyHere),
                      ]),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, height: 1.4, color: Brand.ink),
                    ),
                  )),
                const Spacer(),
                Text(meta, style: const TextStyle(fontSize: 12.5, color: Brand.mute)),
              ]),
            ),
          ),
        ]),
      );

  // 3. Explainer: tap the right side to step through What happened / Why it matters / What next.
  Widget _explainer() {
    final labels = [t('What happened', 'என்ன நடந்தது'), t('Why it matters', 'ஏன் முக்கியம்'), t('What next', 'அடுத்து என்ன')];
    return Stack(fit: StackFit.expand, children: [
      photo,
      const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x66000000), Colors.transparent], stops: [0, .3]))),
      Positioned(
        top: 12, left: 12, right: 12,
        child: Row(children: [
          for (var i = 0; i < 3; i++)
            Expanded(child: Container(
              height: 3, margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(color: i <= step ? Colors.white : Colors.white38, borderRadius: BorderRadius.circular(2)),
            )),
        ]),
      ),
      Positioned(top: 26, left: 18, child: ScopeBadge(card.scope, district: district, tamil: tamil)),
      Positioned(
        left: 12, right: 12, bottom: 12,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: Container(
            key: ValueKey(step),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(color: Brand.paper, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(card.headline, maxLines: 3, overflow: TextOverflow.ellipsis, style: Brand.headline(_size(22), tamil: tamil)),
              const SizedBox(height: 10),
              Text('${labels[step].toUpperCase()} · ${step + 1} ${t('of', '/')} 3',
                  style: const TextStyle(color: Brand.local, fontWeight: FontWeight.w800, fontSize: 11.5, letterSpacing: .4)),
              const SizedBox(height: 4),
              Text(card.steps![step], style: const TextStyle(fontSize: 15, height: 1.4, color: Brand.ink, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text(step < 2 ? t('Tap right for ${labels[step + 1].toLowerCase()}', 'அடுத்ததற்கு வலப்பக்கம் தட்டவும்') : meta,
                  style: const TextStyle(fontSize: 12, color: Brand.mute)),
            ]),
          ),
        ),
      ),
      // Right third: next step (after the last step, opens the story). Left side: back a step.
      if (widget.active) ...[
        Positioned(top: 0, bottom: 0, right: 0, width: 120, child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            HapticFeedback.selectionClick();
            if (step < 2) { setState(() => step++); } else { widget.onOpen?.call(); }
          },
        )),
        if (step > 0)
          Positioned(top: 0, bottom: 0, left: 0, width: 80, child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => setState(() => step--),
          )),
      ],
    ]);
  }

  // 4. Quote: who said what, in their exact words, speaker large in black and white.
  Widget _quote() => Stack(fit: StackFit.expand, children: [
        SlowZoom(active: widget.active, child: ColorFiltered(colorFilter: _grey, child: CardPhoto(card.imageUrl, card.scope))),
        const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0xF0141414), Color(0x66141414)]))),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ScopeBadge(card.topic == 'politics' ? 'pol' : card.scope, district: district, tamil: tamil),
            const SizedBox(height: 6),
            Text('“', style: Brand.headline(96, color: Brand.tn).copyWith(height: .9)),
            Flexible(child: Text(card.quote!, maxLines: 7, overflow: TextOverflow.ellipsis,
                style: Brand.headline(card.quote!.length > 120 ? 22 : 28, color: Colors.white, tamil: _isTamil(card.quote!)))),
            const Spacer(),
            if (card.quoteBy != null)
              Text(card.quoteBy!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 4),
            Text(card.headline, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.35)),
            const SizedBox(height: 6),
            Text('$meta  ·  ${t('quote checked', 'மேற்கோள் சரிபார்க்கப்பட்டது')}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
          ]),
        ),
      ]);

  // 5. Developing: a live story as a timeline, newest on top.
  Widget _developing() => ColoredBox(
        color: Brand.paper,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(flex: 8, child: Stack(fit: StackFit.expand, children: [
            photo,
            Positioned(top: 12, left: 12, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: Brand.local, borderRadius: BorderRadius.circular(99)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 7, height: 7, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Text(t('LIVE · updated ${_ago(card.createdAt)}', 'நேரலை · ${_ago(card.createdAt)}'),
                    style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800)),
              ]),
            )),
          ])),
          Expanded(
            flex: 11,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(card.headline, maxLines: 3, overflow: TextOverflow.ellipsis, style: Brand.headline(_size(25), tamil: tamil)),
                const SizedBox(height: 10),
                for (final (i, e) in card.timeline!.take(4).indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        margin: const EdgeInsets.only(top: 4, right: 10),
                        width: 9, height: 9,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: i == 0 ? Brand.local : Brand.line),
                      ),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.time, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: Brand.mute)),
                        Text(e.text, maxLines: 2, overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13.5, height: 1.3, color: Brand.ink, fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w500)),
                      ])),
                    ]),
                  ),
                const Spacer(),
                Text(meta, style: const TextStyle(fontSize: 12, color: Brand.mute)),
              ]),
            ),
          ),
        ]),
      );

  // 6. Video: a news channel's clip. The thumbnail shows in the deck; play opens it.
  Widget _video() {
    final id = card.video!['id'] as String;
    return Stack(fit: StackFit.expand, children: [
      SlowZoom(active: widget.active, child: CardPhoto('https://i.ytimg.com/vi/$id/hqdefault.jpg', card.scope)),
      _shade,
      Center(child: GestureDetector(
        onTap: () => VideoScreen.open(context, videoId: id, headline: card.headline,
            channel: (card.video!['channel'] ?? 'News channel') as String, onReadStory: widget.onOpen),
        child: Container(
          width: 68, height: 68,
          decoration: const BoxDecoration(color: Color(0xE6FFFFFF), shape: BoxShape.circle),
          child: const Icon(Icons.play_arrow_rounded, size: 44, color: Brand.ink),
        ),
      )),
      Positioned(left: 20, right: 20, bottom: 20, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ScopeBadge(card.scope, district: district, tamil: tamil),
        const SizedBox(height: 10),
        Text(card.headline, maxLines: 4, overflow: TextOverflow.ellipsis, style: Brand.headline(_size(30), color: Colors.white, tamil: tamil)),
        const SizedBox(height: 8),
        Row(children: [
          const Icon(Icons.smart_display, color: Color(0xFFFF3B30), size: 16),
          const SizedBox(width: 6),
          Expanded(child: Text('${card.video!['channel'] ?? t('News channel', 'செய்தி சேனல்')} · YouTube',
              style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700))),
        ]),
      ])),
    ]);
  }

  // Number card: the photo sits behind a strong wash of the scope colour; the figure counts up as it lands.
  Widget _number() => Stack(fit: StackFit.expand, children: [
        photo,
        ColoredBox(color: Brand.scope(card.scope).withValues(alpha: card.imageUrl == null ? 1 : .84)),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ScopeBadge(card.scope, district: district, tamil: tamil),
            const Spacer(),
            FittedBox(child: CountUp(card.bigNumber ?? '', active: widget.active,
                style: Brand.headline(118, color: Brand.onScope(card.scope)).copyWith(height: .95))),
            const SizedBox(height: 8),
            Text(card.headline, maxLines: 4, overflow: TextOverflow.ellipsis, style: Brand.headline(_size(26), color: Brand.onScope(card.scope), tamil: tamil)),
            const SizedBox(height: 8),
            Text(meta, style: TextStyle(fontSize: 13, color: Brand.onScope(card.scope).withValues(alpha: .8))),
          ]),
        ),
      ]);

  // Two-sides card: photo behind a dark ink wash.
  Widget _sides() => Stack(fit: StackFit.expand, children: [
        SlowZoom(active: widget.active, child: CardPhoto(card.imageUrl, 'pol')),
        ColoredBox(color: Brand.ink.withValues(alpha: card.imageUrl == null ? 1 : .86)),
        Padding(
        padding: const EdgeInsets.fromLTRB(14, 20, 14, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: _text(Colors.white, badge: 'pol')),
          const Spacer(),
          Container(
            decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 1.5), borderRadius: BorderRadius.circular(16)),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: _side('Government says', card.sideGovt, Brand.ink, Colors.white)),
                Expanded(child: _side('Opposition says', card.sideOpp, Colors.white, Brand.ink)),
              ]),
            ),
          ),
          const Spacer(),
          if (card.recordShows != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0xFF2A2A2A), borderRadius: BorderRadius.circular(14)),
              child: Text.rich(TextSpan(children: [
                const TextSpan(text: 'Record shows · ', style: TextStyle(color: Brand.tn, fontWeight: FontWeight.w700)),
                TextSpan(text: card.recordShows),
              ]), style: const TextStyle(color: Colors.white, fontSize: 13.5)),
            ),
        ]),
      ),
      ]);

  Widget _side(String label, String? text, Color bg, Color fg) => Container(
        color: bg,
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(text ?? '', style: TextStyle(color: fg, fontSize: 14, height: 1.35)),
        ]),
      );

  Widget _text(Color color, {String? badge}) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ScopeBadge(badge ?? card.scope, district: district, tamil: tamil),
        const SizedBox(height: 10),
        Text(card.headline, maxLines: 5, overflow: TextOverflow.ellipsis, style: Brand.headline(_size(34), color: color, tamil: tamil)),
        const SizedBox(height: 8),
        Text(meta, style: TextStyle(fontSize: 13, color: color.withValues(alpha: .8))),
      ]);
}

/// The outlet's photo, or the scope shape when there is none or it fails to load.
class CardPhoto extends StatelessWidget {
  const CardPhoto(this.url, this.scope, {super.key});
  final String? url;
  final String scope;

  @override
  Widget build(BuildContext context) => url == null
      ? ShapeCover(scope)
      : kIsWeb
          // outlets' image servers don't allow cross-site reads, so on web show them as plain <img>
          ? Image.network(url!, fit: BoxFit.cover, webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
              errorBuilder: (_, __, ___) => ShapeCover(scope))
          // on the phone, photos are kept on disk: instant next time, and they still show offline
          : CachedNetworkImage(imageUrl: url!, fit: BoxFit.cover, fadeInDuration: const Duration(milliseconds: 150),
              placeholder: (_, __) => const ColoredBox(color: Color(0xFF2A2A2A)),
              errorWidget: (_, __, ___) => ShapeCover(scope));
}

/// The same photo source the cards use, for preloading the next few.
ImageProvider photoProvider(String url) => kIsWeb ? NetworkImage(url) : CachedNetworkImageProvider(url);

/// Cover used when there is no licensed photo: the scope's shape, large, on ink.
class ShapeCover extends StatelessWidget {
  const ShapeCover(this.scope, {super.key});
  final String scope;

  @override
  Widget build(BuildContext context) => Container(
        color: Brand.ink,
        alignment: const Alignment(.4, -.4),
        child: CustomPaint(size: const Size(220, 220), painter: ScopeShape(scope)),
      );
}

String _ago(DateTime t) {
  final m = DateTime.now().difference(t).inMinutes;
  if (m < 60) return '$m min ago';
  if (m < 60 * 24) return '${m ~/ 60} hr ago';
  return '${m ~/ 1440} d ago';
}

const _grey = ColorFilter.matrix(<double>[
  .2126, .7152, .0722, 0, 0, .2126, .7152, .0722, 0, 0, .2126, .7152, .0722, 0, 0, 0, 0, 0, 1, 0,
]);

bool _isTamil(String s) => RegExp(r'[\u0B80-\u0BFF]').hasMatch(s);

/// The photo drifts in slowly (Ken Burns) while its card is on top, so the deck never feels static.
class SlowZoom extends StatefulWidget {
  const SlowZoom({super.key, required this.active, required this.child});
  final bool active;
  final Widget child;
  @override
  State<SlowZoom> createState() => _SlowZoomState();
}

class _SlowZoomState extends State<SlowZoom> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 14));

  @override
  void initState() {
    super.initState();
    if (widget.active) c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(SlowZoom old) {
    super.didUpdateWidget(old);
    if (widget.active && !c.isAnimating) c.repeat(reverse: true);
    if (!widget.active && c.isAnimating) c.stop();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (_, child) => Transform.scale(
          scale: 1 + .08 * Curves.easeInOut.transform(c.value),
          alignment: const Alignment(.3, -.2),
          child: child,
        ),
        child: widget.child,
      );
}

/// A figure like "₹7,140" or "48 mm" counts up from zero when its card lands on top.
class CountUp extends StatelessWidget {
  const CountUp(this.text, {super.key, required this.active, required this.style});
  final String text;
  final bool active;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final m = RegExp(r'^([^0-9]*)([0-9][0-9,]*(?:\.[0-9]+)?)(.*)$').firstMatch(text);
    if (!active || m == null) return Text(text, style: style);
    final raw = m.group(2)!;
    final value = double.tryParse(raw.replaceAll(',', '')) ?? 0;
    final decimals = raw.contains('.') ? raw.split('.').last.length : 0;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) {
        var n = v.toStringAsFixed(decimals);
        if (raw.contains(',')) n = _indian(n);
        return Text('${m.group(1)}$n${m.group(3)}', style: style);
      },
    );
  }
}

// 1234567 -> 12,34,567 (Indian grouping, as Indian outlets write figures).
String _indian(String n) {
  final parts = n.split('.');
  var s = parts[0];
  if (s.length > 3) {
    final last = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final groups = <String>[];
    while (rest.length > 2) { groups.insert(0, rest.substring(rest.length - 2)); rest = rest.substring(0, rest.length - 2); }
    if (rest.isNotEmpty) groups.insert(0, rest);
    s = '${groups.join(',')},$last';
  }
  return parts.length > 1 ? '$s.${parts[1]}' : s;
}
