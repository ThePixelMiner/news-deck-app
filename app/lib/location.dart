import 'dart:math';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Districts the feed is published for, with a centre point each.
const districts = <String, (double, double)>{
  'Chennai': (13.0827, 80.2707),
  'Madurai': (9.9252, 78.1198),
  'Coimbatore': (11.0168, 76.9558),
  'Tiruchirappalli': (10.7905, 78.7047),
  'Tirunelveli': (8.7139, 77.7567),
  'Salem': (11.6643, 78.1460),
};

/// The saved district, else the nearest one to the phone's location, else null (ask the reader).
Future<String?> savedOrNearestDistrict() async {
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString('district');
  if (saved != null && districts.containsKey(saved)) return saved;
  try {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;
    final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 10)));
    final nearest = districts.entries
        .map((e) => (e.key, _km(p.latitude, p.longitude, e.value.$1, e.value.$2)))
        .reduce((a, b) => a.$2 <= b.$2 ? a : b);
    // Too far from every covered district (e.g. outside Tamil Nadu): let the reader choose.
    if (nearest.$2 > 150) return null;
    await prefs.setString('district', nearest.$1);
    return nearest.$1;
  } catch (_) {
    return null;
  }
}

Future<void> saveDistrict(String d) async => (await SharedPreferences.getInstance()).setString('district', d);

double _km(double la1, double lo1, double la2, double lo2) {
  const r = 6371.0;
  double rad(double d) => d * pi / 180;
  final a = pow(sin(rad(la2 - la1) / 2), 2) + cos(rad(la1)) * cos(rad(la2)) * pow(sin(rad(lo2 - lo1) / 2), 2);
  return 2 * r * asin(sqrt(a));
}
