import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

/// Reads the static feed the pipeline publishes to Cloudflare R2. No API server.
/// Every file read is also kept on the phone, so the app opens instantly and works with no signal:
/// [cached] returns the kept copy at once; the network copy replaces it when it arrives.
class Api {
  Api(this.feedBase);
  final String feedBase;

  /// When the copy being shown was fetched; null while it's fresh from the network this session.
  DateTime? offlineSince;

  static const _keep = 'feedcache:';
  static const _maxCards = 80; // opened stories kept on the phone

  Future<Map<String, dynamic>> _get(String path) async {
    try {
      final res = await http.get(Uri.parse('$feedBase/$path')).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) throw Exception('GET $path ${res.statusCode}');
      final body = utf8.decode(res.bodyBytes);
      unawaited(_store(path, body));
      return jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      // No signal (or the server is slow): fall back to the copy on the phone.
      final kept = await cached(path);
      if (kept != null) return kept;
      rethrow;
    }
  }

  Future<void> _store(String path, String body) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('$_keep$path', body);
    await p.setString('$_keep$path@', DateTime.now().toIso8601String());
    if (path.startsWith('cards/')) {
      // Keep only the most recent opened stories.
      final order = (p.getStringList('${_keep}cards') ?? [])..remove(path)..add(path);
      while (order.length > _maxCards) {
        final old = order.removeAt(0);
        await p.remove('$_keep$old');
        await p.remove('$_keep$old@');
      }
      await p.setStringList('${_keep}cards', order);
    }
  }

  /// The copy kept on the phone, or null.
  Future<Map<String, dynamic>?> cached(String path) async {
    final p = await SharedPreferences.getInstance();
    final s = p.getString('$_keep$path');
    if (s == null) return null;
    return jsonDecode(s) as Map<String, dynamic>;
  }

  Future<DateTime?> cachedAt(String path) async {
    final s = (await SharedPreferences.getInstance()).getString('$_keep$path@');
    return s == null ? null : DateTime.tryParse(s);
  }

  static String _slug(String d) => d.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-');
  static String deckPath(String district, String lang) => 'feed/${_slug(district)}/$lang/deck.json';
  static String ringsPath(String district, String lang) => 'feed/${_slug(district)}/$lang/rings.json';

  static List<DeckCard> _deck(Map<String, dynamic> j) => [for (final c in j['cards']) DeckCard.fromJson(c)];
  static List<Ring> _rings(Map<String, dynamic> j) => [for (final r in j['rings']) Ring.fromJson(r)];

  Future<List<DeckCard>> deck(String district, String lang) async => _deck(await _get(deckPath(district, lang)));
  Future<List<Ring>> rings(String district, String lang) async => _rings(await _get(ringsPath(district, lang)));

  /// The edition kept on the phone, for an instant first screen. Null if there is none yet.
  Future<(List<Ring>, List<DeckCard>, DateTime?)?> cachedEdition(String district, String lang) async {
    final d = await cached(deckPath(district, lang));
    if (d == null) return null;
    final r = await cached(ringsPath(district, lang));
    return (r == null ? <Ring>[] : _rings(r), _deck(d), await cachedAt(deckPath(district, lang)));
  }

  Future<Map<String, dynamic>> card(String id) => _get('cards/$id.json');

  /// Fetch a story in the background so it opens instantly (and offline) later.
  Future<void> prefetchCard(String id) async {
    if (await cached('cards/$id.json') != null) return;
    try { await _get('cards/$id.json'); } catch (_) {}
  }

  /// Media report card data for every outlet.
  Future<Map<String, dynamic>> media() => _get('media.json');
}
