class CityPreset {
  const CityPreset({
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final double latitude;
  final double longitude;
}

const cityPresets = <CityPreset>[
  CityPreset(name: 'Adana', latitude: 37.0000, longitude: 35.3213),
  CityPreset(name: 'Ankara', latitude: 39.9334, longitude: 32.8597),
  CityPreset(name: 'Antalya', latitude: 36.8969, longitude: 30.7133),
  CityPreset(name: 'Bursa', latitude: 40.1885, longitude: 29.0610),
  CityPreset(name: 'Diyarbakır', latitude: 37.9144, longitude: 40.2306),
  CityPreset(name: 'Erzurum', latitude: 39.9055, longitude: 41.2658),
  CityPreset(name: 'Gaziantep', latitude: 37.0662, longitude: 37.3833),
  CityPreset(name: 'İstanbul', latitude: 41.0082, longitude: 28.9784),
  CityPreset(name: 'İzmir', latitude: 38.4237, longitude: 27.1428),
  CityPreset(name: 'Kayseri', latitude: 38.7205, longitude: 35.4826),
  CityPreset(name: 'Konya', latitude: 37.8746, longitude: 32.4932),
  CityPreset(name: 'Mersin', latitude: 36.8121, longitude: 34.6415),
  CityPreset(name: 'Samsun', latitude: 41.2867, longitude: 36.33),
  CityPreset(name: 'Trabzon', latitude: 41.0027, longitude: 39.7168),
];
