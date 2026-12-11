import 'package:geomag/geomag.dart';
void main() {
  final g = GeoMag();
  for (final p in [
    ['Rosetta', 31.4044, 30.4164],
    ['Cairo', 30.0444, 31.2357],
    ['Riyadh', 24.7136, 46.6753],
    ['Mecca', 21.4225, 39.8262],
    ['London', 51.5074, -0.1278],
    ['NewYork', 40.7128, -74.0060],
  ]) {
    final r = g.calculate(p[1] as double, p[2] as double, 0, DateTime(2026, 12, 11));
    print('${p[0]}: declination=${r.dec.toStringAsFixed(2)}');
  }
}
