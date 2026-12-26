import 'package:flutter/foundation.dart';

/// A built-in city entry with 0.1°-rounded coordinates and a seasonal PM2.5
/// fallback (`docs/heartwood-decisions.md` §5, `docs/heartwood-engine-spec.md` §5.9).
@immutable
class CityEntry {
  const CityEntry({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.seasonalPm25,
  });

  final String name;
  final double latitude;
  final double longitude;
  final int seasonalPm25;
}

const List<CityEntry> kBuiltInCities = [
  CityEntry(name: 'Gurugram', latitude: 28.5, longitude: 77.0, seasonalPm25: 180),
  CityEntry(name: 'Delhi', latitude: 28.6, longitude: 77.2, seasonalPm25: 195),
  CityEntry(name: 'Noida', latitude: 28.5, longitude: 77.4, seasonalPm25: 185),
  CityEntry(name: 'Mumbai', latitude: 19.1, longitude: 72.9, seasonalPm25: 72),
  CityEntry(name: 'Bengaluru', latitude: 13.0, longitude: 77.6, seasonalPm25: 42),
  CityEntry(name: 'Chennai', latitude: 13.1, longitude: 80.3, seasonalPm25: 38),
  CityEntry(name: 'Kolkata', latitude: 22.6, longitude: 88.4, seasonalPm25: 110),
  CityEntry(name: 'Hyderabad', latitude: 17.4, longitude: 78.5, seasonalPm25: 58),
  CityEntry(name: 'Pune', latitude: 18.5, longitude: 73.9, seasonalPm25: 54),
  CityEntry(name: 'Ahmedabad', latitude: 23.0, longitude: 72.6, seasonalPm25: 95),
  CityEntry(name: 'Jaipur', latitude: 26.9, longitude: 75.8, seasonalPm25: 90),
  CityEntry(name: 'London', latitude: 51.5, longitude: -0.1, seasonalPm25: 12),
  CityEntry(name: 'New York', latitude: 40.7, longitude: -74.0, seasonalPm25: 14),
];

/// Looks up [name] in [kBuiltInCities] (case-insensitive), falling back to Gurugram.
CityEntry cityByName(String name) {
  final target = name.trim().toLowerCase();
  for (final city in kBuiltInCities) {
    if (city.name.toLowerCase() == target) return city;
  }
  return kBuiltInCities.first;
}
