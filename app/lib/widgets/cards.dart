import 'package:flutter/material.dart';
import '../models.dart';
import '../theme.dart';

/// Small pill with the scope's shape: red dot, yellow half-sun, violet square, blue ring, ink/white halves.
class ScopeBadge extends StatelessWidget {
  const ScopeBadge(this.scope, {super.key, this.district = '', this.tamil = false});
  final String scope, district;
  final bool tamil;

  @override
  Widget build(BuildContext context) => Container(
        height: 28,
        padding: const EdgeInsets.only(left: 9, right: 11),
        decoration: BoxDecoration(color: Brand.paper, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          CustomPaint(size: const Size(13, 13), painter: ScopeShape(scope)),
          const SizedBox(width: 7),
          Text(scopeName(scope, district: district, tamil: tamil),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Brand.ink)),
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

/// One card face. Three styles only: photo, number, sides.
class CardFace extends StatelessWidget {
  const CardFace(this.card, {super.key, required this.district, required this.tamil});
  final DeckCard card;
  final String district;
  final bool tamil;

  // Long headlines (Tamil runs long) step down in size so they never crowd the card.
  double _size(double base) {
    final n = card.headline.length;
    return n > 90 ? base * .72 : n > 65 ? base * .82 : n > 45 ? base * .92 : base;
  }

  String get meta => [
        if (card.outlet != null) card.outlet!.split(':').first,
        _ago(card.createdAt),
        card.sourceCount == 1 ? '1 source only' : '${card.sourceCount} sources',
      ].join('  ·  ');

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: switch (card.style) {
          'number' => _number(),
          'sides' => _sides(),
          _ => _photo(),
        },
      );

  Widget _photo() => Stack(fit: StackFit.expand, children: [
        CardPhoto(card.imageUrl, card.scope),
        const DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [.45, .8],
                    colors: [Colors.transparent, Color(0xDD0A0A0A)]))),
        Positioned(left: 20, right: 20, bottom: 20, child: _text(Colors.white)),
      ]);

  // Number card: the photo sits behind a strong wash of the scope colour, so the figure still leads.
  Widget _number() => Stack(fit: StackFit.expand, children: [
        CardPhoto(card.imageUrl, card.scope),
        ColoredBox(color: Brand.scope(card.scope).withValues(alpha: card.imageUrl == null ? 1 : .84)),
        Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ScopeBadge(card.scope, district: district, tamil: tamil),
          const Spacer(),
          FittedBox(
              child: Text(card.bigNumber ?? '',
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
        CardPhoto(card.imageUrl, 'pol'),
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
      : Image.network(url!, fit: BoxFit.cover,
          // outlets' image servers don't allow cross-site reads, so on web show them as plain <img>
          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
          errorBuilder: (_, __, ___) => ShapeCover(scope));
}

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
