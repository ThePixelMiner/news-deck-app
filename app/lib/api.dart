import 'dart:convert';
import 'package:http/http.dart' as http;
import 'models.dart';

class Api {
  Api(this.base);
  final String base;

  Future<Map<String, dynamic>> _get(String path, Map<String, String> query) async {
    final res = await http.get(Uri.parse('$base$path').replace(queryParameters: query));
    if (res.statusCode != 200) throw Exception('GET $path ${res.statusCode}');
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<List<DeckCard>> deck(String district, String lang) async =>
      [for (final c in (await _get('/v1/deck', {'district': district, 'lang': lang}))['cards']) DeckCard.fromJson(c)];

  Future<List<Ring>> rings(String district, String lang) async =>
      [for (final r in (await _get('/v1/rings', {'district': district, 'lang': lang}))['rings']) Ring.fromJson(r)];

  Future<Map<String, dynamic>> card(String id) => _get('/v1/cards/$id', {});
}
