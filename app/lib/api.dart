import 'dart:convert';
import 'package:http/http.dart' as http;
import 'models.dart';

/// Reads the static feed the pipeline publishes to Cloudflare R2. No API server.
class Api {
  Api(this.feedBase);
  final String feedBase; // e.g. https://feed.example.app

  Future<Map<String, dynamic>> _get(String path) async {
    final res = await http.get(Uri.parse('$feedBase/$path'));
    if (res.statusCode != 200) throw Exception('GET $path ${res.statusCode}');
    return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  }

  static String _slug(String d) => d.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-');

  Future<List<DeckCard>> deck(String district, String lang) async =>
      [for (final c in (await _get('feed/${_slug(district)}/$lang/deck.json'))['cards']) DeckCard.fromJson(c)];

  Future<List<Ring>> rings(String district, String lang) async =>
      [for (final r in (await _get('feed/${_slug(district)}/$lang/rings.json'))['rings']) Ring.fromJson(r)];

  Future<Map<String, dynamic>> card(String id) => _get('cards/$id.json');

  /// Media report card data for every outlet.
  Future<Map<String, dynamic>> media() => _get('media.json');
}
