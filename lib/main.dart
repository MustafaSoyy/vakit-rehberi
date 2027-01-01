import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_compass/flutter_compass.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/cities.dart';
import 'models/prayer_day.dart';
import 'services/location_service.dart';
import 'services/timetable_cache.dart';
import 'services/notification_service.dart';
import 'services/prayer_times_service.dart';
import 'utils/qibla_calculator.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.initialize();
  runApp(const VakitRehberiApp());
}

class AppColors {
  static const green = Color(0xFF145B45);
  static const deepGreen = Color(0xFF0C3D31);
  static const mint = Color(0xFFE7F1EB);
  static const cream = Color(0xFFF7F8F3);
  static const text = Color(0xFF1C2C26);
  static const muted = Color(0xFF78857E);
  static const gold = Color(0xFFE3B96F);
  static const border = Color(0xFFE7ECE7);
}

class VakitRehberiApp extends StatelessWidget {
  const VakitRehberiApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.green,
      brightness: Brightness.light,
      surface: AppColors.cream,
    );

    return MaterialApp(
      title: 'Vakit Rehberi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: AppColors.cream,
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.cream,
          foregroundColor: AppColors.text,
          elevation: 0,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: AppColors.mint,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.green : AppColors.muted,
            );
          }),
        ),
      ),
      home: const AppShell(),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  final _prayerService = PrayerTimesService();
  final _locationService = LocationService();
  Timer? _clock;

  int _selectedTab = 0;
  String _cityName = 'İstanbul';
  double _latitude = 41.0082;
  double _longitude = 28.9784;
  bool _isLoading = true;
  bool _notificationsEnabled = false;
  String? _error;
  List<PrayerDay> _days = const [];
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final tick = DateTime.now();
      final changedDay = !DateUtils.isSameDay(tick, _now);
      setState(() => _now = tick);
      if (changedDay) unawaited(_refreshTimes(silent: true));
    });
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    _prayerService.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshTimes(silent: true);
    }
  }

  Future<void> _bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _cityName = prefs.getString('cityName') ?? 'İstanbul';
      _latitude = prefs.getDouble('latitude') ?? 41.0082;
      _longitude = prefs.getDouble('longitude') ?? 28.9784;
      _notificationsEnabled = prefs.getBool('notificationsEnabled') ?? false;
    });
    await _refreshTimes();
  }

  Future<void> _saveLocation() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cityName', _cityName);
    await prefs.setDouble('latitude', _latitude);
    await prefs.setDouble('longitude', _longitude);
  }

  static const _cacheKey = 'timetable.v1';
  int _refreshGeneration = 0;

  Future<SharedPreferences?> _localStore() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  Future<void> _refreshTimes({bool silent = false}) async {
    if (!mounted) return;
    final generation = ++_refreshGeneration;
    final prefs = await _localStore();
    if (!mounted || generation != _refreshGeneration) return;
    final snapshot = prefs?.get(_cacheKey);
    final cached = cachedDays(snapshot is String ? snapshot : null,
        _latitude, _longitude, DateTime.now());
    if (cached.isNotEmpty && _days.isEmpty) {
      setState(() {
        _days = cached;
        _isLoading = false;
        _error = 'Kayıtlı vakitler gösteriliyor. Güncelleme deneniyor.';
      });
    }
    if (!silent && cached.isEmpty) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final today = DateTime.now();
      final tomorrow = DateTime(today.year, today.month, today.day + 1);
      final results = await Future.wait([
        _prayerService.fetchDay(
          latitude: _latitude,
          longitude: _longitude,
          date: today,
        ),
        _prayerService.fetchDay(
          latitude: _latitude,
          longitude: _longitude,
          date: tomorrow,
        ),
      ]);

      if (!mounted || generation != _refreshGeneration) return;
      setState(() {
        _days = results;
        _isLoading = false;
        _error = null;
      });

      try {
        await prefs?.setString(_cacheKey,
            timetableSnapshot(_latitude, _longitude, results));
      } catch (_) {
        // A storage failure must not invalidate a successful network response.
      }
      if (!mounted || generation != _refreshGeneration) return;
      if (_notificationsEnabled) {
        try {
          await NotificationService.instance.scheduleNextTwoDays(_days);
        } catch (_) {
          if (!mounted || generation != _refreshGeneration) return;
          setState(() => _error = 'Vakitler güncel. Bildirimler güncellenemedi.');
        }
      }
    } catch (error) {
      if (!mounted || generation != _refreshGeneration) return;
      setState(() {
        _isLoading = false;
        if (cached.isNotEmpty) _days = cached;
        _error = cached.isEmpty
            ? _friendlyError(error)
            : 'Güncelleme başarısız. Bu konum için kayıtlı vakitler gösteriliyor.';
      });
    }
  }

  String _friendlyError(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '');
    if (message.contains('SocketException') || message.contains('Failed host lookup')) {
      return 'İnternet bağlantısı kurulamadı. Bağlantınızı kontrol edip tekrar deneyin.';
    }
    return message;
  }

  int _locationGeneration = 0;

  Future<void> _selectCity(CityPreset city) async {
    ++_locationGeneration;
    ++_refreshGeneration;
    Navigator.of(context).pop();
    setState(() {
      _days = const [];
      _cityName = city.name;
      _latitude = city.latitude;
      _longitude = city.longitude;
    });
    await _saveLocation();
    await _refreshTimes();
  }

  Future<void> _useDeviceLocation(BuildContext sheetContext) async {
    final request = ++_locationGeneration;
    try {
      final coordinates = await _locationService.getCurrentCoordinates();
      if (!mounted || !sheetContext.mounted || request != _locationGeneration) {
        return;
      }
      if (ModalRoute.of(sheetContext)?.isCurrent != true) return;
      Navigator.of(sheetContext).pop();
      ++_refreshGeneration;
      setState(() {
        _days = const [];
        _cityName = 'Mevcut konum';
        _latitude = coordinates.latitude;
        _longitude = coordinates.longitude;
      });
      await _saveLocation();
      await _refreshTimes();
    } catch (error) {
      if (!mounted || request != _locationGeneration) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _openCityPicker() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.72,
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD9E1DB),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Konum seç',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _useDeviceLocation(sheetContext),
                      icon: const Icon(Icons.my_location_rounded, color: AppColors.green),
                      tooltip: 'Mevcut konumumu kullan',
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.separated(
                  itemCount: cityPresets.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, indent: 22, endIndent: 22),
                  itemBuilder: (context, index) {
                    final city = cityPresets[index];
                    final selected = city.name == _cityName;
                    return ListTile(
                      title: Text(city.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      trailing: selected
                          ? const Icon(Icons.check_circle_rounded, color: AppColors.green)
                          : const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                      onTap: () => _selectCity(city),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleNotifications(bool enabled) async {
    if (enabled) {
      final granted = await NotificationService.instance.requestPermission();
      if (!granted) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bildirim izni verilmedi. Telefon ayarlarını kontrol edin.')),
        );
        return;
      }
      if (_days.isEmpty) await _refreshTimes();
      if (!mounted) return;
      if (_days.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Önce vakitleri yenileyin, ardından bildirimleri açın.')),
        );
        return;
      }
      final count = await NotificationService.instance.scheduleNextTwoDays(_days);
      if (!mounted) return;
      if (count == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gelecek vakitler için takvimi yenileyin.')),
        );
        return;
      }
    } else {
      await NotificationService.instance.cancelAll();
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notificationsEnabled', enabled);
    if (mounted) setState(() => _notificationsEnabled = enabled);
  }

  PrayerTime? get _nextPrayer {
    final upcoming = _days
        .expand((day) => day.prayerEntries)
        .where((prayer) => prayer.at.isAfter(_now.subtract(const Duration(seconds: 1))))
        .toList()
      ..sort((a, b) => a.at.compareTo(b.at));
    return upcoming.isEmpty ? null : upcoming.first;
  }

  @override
  Widget build(BuildContext context) {
    final nextPrayer = _nextPrayer;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _selectedTab,
          children: [
            PrayerHomePage(
              cityName: _cityName,
              days: _days,
              now: _now,
              nextPrayer: nextPrayer,
              isLoading: _isLoading,
              error: _error,
              onPickCity: _openCityPicker,
              onRefresh: _refreshTimes,
            ),
            QiblaPage(latitude: _latitude, longitude: _longitude, cityName: _cityName),
            SettingsPage(
              cityName: _cityName,
              notificationsEnabled: _notificationsEnabled,
              onPickCity: _openCityPicker,
              onToggleNotifications: _toggleNotifications,
              onRefresh: _refreshTimes,
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTab,
        onDestinationSelected: (index) => setState(() => _selectedTab = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.access_time_rounded), label: 'Vakitler'),
          NavigationDestination(icon: Icon(Icons.explore_rounded), label: 'Kıble'),
          NavigationDestination(icon: Icon(Icons.tune_rounded), label: 'Ayarlar'),
        ],
      ),
    );
  }
}

class PrayerHomePage extends StatelessWidget {
  const PrayerHomePage({
    required this.cityName,
    required this.days,
    required this.now,
    required this.nextPrayer,
    required this.isLoading,
    required this.error,
    required this.onPickCity,
    required this.onRefresh,
    super.key,
  });

  final String cityName;
  final List<PrayerDay> days;
  final DateTime now;
  final PrayerTime? nextPrayer;
  final bool isLoading;
  final String? error;
  final VoidCallback onPickCity;
  final Future<void> Function({required bool silent}) onRefresh;

  @override
  Widget build(BuildContext context) {
    final today = days.where((d) => DateUtils.isSameDay(d.date, now)).firstOrNull;
    final tomorrowDate = DateTime(now.year, now.month, now.day + 1);
    final tomorrow = days.where((d) => DateUtils.isSameDay(d.date, tomorrowDate)).firstOrNull;
    final remaining = nextPrayer == null ? Duration.zero : nextPrayer!.at.difference(now);

    return RefreshIndicator(
      onRefresh: () => onRefresh(silent: false),
      color: AppColors.green,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.mint,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.nightlight_round, color: AppColors.green, size: 24),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('VAKİT REHBERİ', style: TextStyle(fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w800, color: AppColors.green)),
                          SizedBox(height: 2),
                          Text('Günün ibadet saatleri', style: TextStyle(fontSize: 13, color: AppColors.muted)),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: onPickCity,
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.location_on_outlined, size: 16, color: AppColors.green),
                            const SizedBox(width: 4),
                            Text(cityName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            const SizedBox(width: 3),
                            const Icon(Icons.keyboard_arrow_down_rounded, size: 17),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(_turkishDate(now), style: const TextStyle(fontSize: 14, color: AppColors.muted, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                _NextPrayerCard(
                  nextPrayer: nextPrayer,
                  remaining: remaining,
                  isLoading: isLoading,
                ),
                const SizedBox(height: 25),
                Row(
                  children: [
                    const Expanded(
                      child: Text('Bugünün vakitleri', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.text)),
                    ),
                    IconButton(
                      onPressed: () => onRefresh(silent: false),
                      icon: const Icon(Icons.refresh_rounded, color: AppColors.green),
                      tooltip: 'Yenile',
                    ),
                  ],
                ),
                if (tomorrow != null)
                  Card(
                    color: Colors.white,
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 14),
                    child: ExpansionTile(
                      key: PageStorageKey('tomorrow-$cityName-$tomorrowDate'),
                      leading: const Icon(Icons.calendar_month_outlined, color: AppColors.green),
                      title: const Text('Yarının vakitleri'),
                      subtitle: Text(_turkishDate(tomorrow.date)),
                      childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                      children: [
                        for (final entry in tomorrow.entries)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                Expanded(child: Text(entry.name)),
                                Text(entry.timeText, style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                )),
                              ],
                            ),
                          ),
                        TextButton.icon(
                          icon: const Icon(Icons.copy_outlined),
                          label: const Text('Vakitleri kopyala'),
                          onPressed: () async {
                            final report = [
                              '$cityName · ${_turkishDate(tomorrow.date)}',
                              for (final e in tomorrow.entries) '${e.name}  ${e.timeText}',
                            ].join('\n');
                            try {
                              await Clipboard.setData(ClipboardData(text: report));
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Panoya erişilemedi.')),
                                );
                              }
                              return;
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Yarının vakitleri kopyalandı.')),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                if (error != null) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3E8),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFF4D7BB)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline_rounded, color: Color(0xFF9A5A21)),
                        const SizedBox(width: 9),
                        Expanded(child: Text(error!, style: const TextStyle(color: Color(0xFF7B4B23), fontSize: 13, height: 1.35))),
                      ],
                    ),
                  ),
                ],
                if (isLoading && today == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 44),
                    child: Center(child: CircularProgressIndicator(color: AppColors.green)),
                  )
                else if (today != null)
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cardWidth = (constraints.maxWidth - 12) / 2;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: today.entries.map((prayer) {
                          final isNext = prayer.isPrayer && prayer.key == nextPrayer?.key && prayer.at == nextPrayer?.at;
                          return SizedBox(
                            width: cardWidth,
                            child: _PrayerTile(prayer: prayer, isNext: isNext),
                          );
                        }).toList(),
                      );
                    },
                  )
                else
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Text('Vakitler yüklenemedi. İnternet bağlantınızı kontrol edin.'),
                  ),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: AppColors.mint.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.lightbulb_outline_rounded, color: AppColors.green, size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Vakitler hesaplama servisi üzerinden alınır. Resmî kullanım öncesinde Diyanet takvimiyle karşılaştırın.',
                          style: TextStyle(fontSize: 12, color: AppColors.deepGreen, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _NextPrayerCard extends StatelessWidget {
  const _NextPrayerCard({required this.nextPrayer, required this.remaining, required this.isLoading});

  final PrayerTime? nextPrayer;
  final Duration remaining;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final hours = remaining.inHours.toString().padLeft(2, '0');
    final minutes = (remaining.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (remaining.inSeconds % 60).toString().padLeft(2, '0');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(21, 22, 21, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.green, AppColors.deepGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(color: AppColors.deepGreen.withValues(alpha: 0.17), blurRadius: 20, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Text('SIRADAKİ VAKİT', style: TextStyle(color: Color(0xFFD7E9DE), fontSize: 10, letterSpacing: 1.7, fontWeight: FontWeight.w800))),
              Icon(Icons.auto_awesome_rounded, color: AppColors.gold.withValues(alpha: 0.9), size: 18),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(nextPrayer?.name ?? (isLoading ? 'Yükleniyor' : 'Vakit bulunamadı'), style: const TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w800, letterSpacing: -0.7)),
                    const SizedBox(height: 4),
                    Text(nextPrayer?.timeText ?? '--:--', style: const TextStyle(color: Color(0xFFDAE8E0), fontSize: 16, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('KALAN SÜRE', style: TextStyle(color: Color(0xFFBED5C9), fontSize: 9, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 5),
                  Text(nextPrayer == null ? '--:--:--' : '$hours:$minutes:$seconds', style: const TextStyle(color: AppColors.gold, fontSize: 23, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.16)),
          const SizedBox(height: 12),
          const Row(
            children: [
              Icon(Icons.notifications_none_rounded, size: 16, color: Color(0xFFD7E9DE)),
              SizedBox(width: 7),
              Text('Vakit hatırlatmalarını Ayarlar’dan açabilirsin.', style: TextStyle(color: Color(0xFFD7E9DE), fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }
}

class _PrayerTile extends StatelessWidget {
  const _PrayerTile({required this.prayer, required this.isNext});

  final PrayerTime prayer;
  final bool isNext;

  IconData get _icon {
    switch (prayer.key) {
      case 'Fajr':
        return Icons.wb_twilight_rounded;
      case 'Sunrise':
        return Icons.wb_sunny_outlined;
      case 'Dhuhr':
        return Icons.light_mode_rounded;
      case 'Asr':
        return Icons.wb_sunny_rounded;
      case 'Maghrib':
        return Icons.wb_twilight_outlined;
      default:
        return Icons.nights_stay_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 13),
      decoration: BoxDecoration(
        color: isNext ? AppColors.mint : Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: isNext ? AppColors.green.withValues(alpha: 0.35) : AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isNext ? AppColors.green : AppColors.cream,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_icon, size: 19, color: isNext ? Colors.white : AppColors.green),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(prayer.name, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: isNext ? AppColors.green : AppColors.muted)),
                const SizedBox(height: 3),
                Text(prayer.timeText, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text, fontFeatures: [FontFeature.tabularFigures()])),
              ],
            ),
          ),
          if (isNext) const Icon(Icons.circle, color: AppColors.green, size: 8),
        ],
      ),
    );
  }
}

class QiblaPage extends StatelessWidget {
  const QiblaPage({required this.latitude, required this.longitude, required this.cityName, super.key});

  final double latitude;
  final double longitude;
  final String cityName;

  @override
  Widget build(BuildContext context) {
    final qiblaBearing = QiblaCalculator.bearingFrom(latitude, longitude);

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
      child: Column(
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('Kıble yönü', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.text)),
          ),
          const SizedBox(height: 5),
          Align(
            alignment: Alignment.centerLeft,
            child: Text('$cityName · Kâbe yönünü bul', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
          ),
          const Spacer(),
          StreamBuilder<CompassEvent>(
            stream: FlutterCompass.events,
            builder: (context, snapshot) {
              final heading = snapshot.data?.heading;
              final relative = QiblaCalculator.relativeAngle(qiblaBearing, heading);
              if (relative == null) {
                return _CompassUnavailable(bearing: qiblaBearing);
              }
              return Column(
                children: [
                  SizedBox(
                    width: 292,
                    height: 292,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            border: Border.all(color: AppColors.border, width: 1.5),
                            boxShadow: [
                              BoxShadow(color: AppColors.green.withValues(alpha: 0.07), blurRadius: 24, spreadRadius: 4),
                            ],
                          ),
                        ),
                        ...List.generate(4, (index) {
                          final angle = (index * 90 - heading!) * math.pi / 180;
                          return Transform.translate(
                            offset: Offset(math.sin(angle) * 123, -math.cos(angle) * 123),
                            child: Text(
                              const ['N', 'E', 'S', 'W'][index],
                              style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w800, fontSize: 12),
                            ),
                          );
                        }),
                        SizedBox(
                          width: 206,
                          height: 206,
                          child: CircularProgressIndicator(
                            value: 1,
                            strokeWidth: 1,
                            color: AppColors.green.withValues(alpha: 0.10),
                          ),
                        ),
                        Transform.rotate(
                          angle: relative * math.pi / 180,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.navigation_rounded, color: AppColors.green, size: 74),
                              Container(
                                width: 5,
                                height: 55,
                                decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(4)),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 20,
                          height: 20,
                          decoration: const BoxDecoration(color: AppColors.deepGreen, shape: BoxShape.circle),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  Text('${qiblaBearing.toStringAsFixed(1)}°', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.green, fontFeatures: [FontFeature.tabularFigures()])),
                  const SizedBox(height: 5),
                  Text('Kuzeye göre kıble açısı', style: TextStyle(color: AppColors.muted.withValues(alpha: 0.95), fontSize: 13)),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: AppColors.mint, borderRadius: BorderRadius.circular(14)),
                    child: Text('Telefonu düz tutun ve pusulayı kalibre edin.', style: const TextStyle(color: AppColors.deepGreen, fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                ],
              );
            },
          ),
          const Spacer(),
          const Text(
            'Pusula doğruluğu cihazın sensörlerine, manyetik alanlara ve kalibrasyona bağlıdır. Yönü çevrenizdeki güvenilir bir kıble göstergesiyle doğrulayın.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, height: 1.45, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _CompassUnavailable extends StatelessWidget {
  const _CompassUnavailable({required this.bearing});

  final double bearing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 292,
      height: 292,
      decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: AppColors.border)),
      child: Padding(
        padding: const EdgeInsets.all(34),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.explore_off_rounded, size: 48, color: AppColors.muted),
            SizedBox(height: 12),
            Text('Pusula sensörü kullanılamıyor', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.text)),
            SizedBox(height: 5),
            Text('Kuzeye göre kıble açısı ${bearing.toStringAsFixed(1)}°', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({
    required this.cityName,
    required this.notificationsEnabled,
    required this.onPickCity,
    required this.onToggleNotifications,
    required this.onRefresh,
    super.key,
  });

  final String cityName;
  final bool notificationsEnabled;
  final VoidCallback onPickCity;
  final ValueChanged<bool> onToggleNotifications;
  final Future<void> Function({required bool silent}) onRefresh;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
      children: [
        const Text('Ayarlar', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.text)),
        const SizedBox(height: 6),
        const Text('Uygulama tercihlerini yönet', style: TextStyle(fontSize: 13, color: AppColors.muted)),
        const SizedBox(height: 24),
        _SettingsCard(
          children: [
            ListTile(
              leading: const _SettingsIcon(icon: Icons.location_on_outlined),
              title: const Text('Konum', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(cityName),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: onPickCity,
            ),
            const Divider(height: 1, indent: 64),
            SwitchListTile.adaptive(
              secondary: const _SettingsIcon(icon: Icons.notifications_active_outlined),
              title: const Text('Vakit bildirimleri', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('İmsak, öğle, ikindi, akşam ve yatsı'),
              value: notificationsEnabled,
              activeColor: AppColors.green,
              onChanged: onToggleNotifications,
            ),
          ],
        ),
        const SizedBox(height: 18),
        _SettingsCard(
          children: const [
            ListTile(
              leading: _SettingsIcon(icon: Icons.calculate_outlined),
              title: Text('Hesaplama yöntemi', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('Türkiye / Diyanet yöntemi · API yöntemi 13'),
            ),
            Divider(height: 1, indent: 64),
            ListTile(
              leading: _SettingsIcon(icon: Icons.info_outline_rounded),
              title: Text('Veri kaynağı', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('AlAdhan Prayer Times API'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: const Color(0xFFFFF3E8), borderRadius: BorderRadius.circular(18)),
          child: const Text(
            'Önemli: AlAdhan, Türkiye/Diyanet yöntemini deneysel olarak listeliyor. Bu sürümdeki saatler resmî Diyanet takviminin yerine geçmez. Yayına çıkmadan önce resmî veri kaynağıyla doğrulama yapılmalıdır.',
            style: TextStyle(fontSize: 12, height: 1.5, color: Color(0xFF754A25)),
          ),
        ),
        const SizedBox(height: 26),
        const Center(child: Text('Vakit Rehberi · MVP 0.1.0', style: TextStyle(fontSize: 12, color: AppColors.muted, fontWeight: FontWeight.w600))),
        const SizedBox(height: 5),
        const Center(child: Text('İki kişilik öğrenci projesi için başlangıç sürümü', style: TextStyle(fontSize: 11, color: AppColors.muted))),
      ],
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(children: children),
    );
  }
}

class _SettingsIcon extends StatelessWidget {
  const _SettingsIcon({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(color: AppColors.mint, borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, color: AppColors.green, size: 20),
    );
  }
}

String _turkishDate(DateTime date) {
  const weekdays = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];
  const months = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
  return '${weekdays[date.weekday - 1]}, ${date.day} ${months[date.month - 1]} ${date.year}';
}
