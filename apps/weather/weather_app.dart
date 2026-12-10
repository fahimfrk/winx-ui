import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import '../../wp81/widgets/metro_controls.dart';
import '../../wp81/wp81_palette.dart';

class WeatherPlace {
  final String name;
  final double lat;
  final double lon;
  const WeatherPlace(this.name, this.lat, this.lon);
}

class WeatherSnapshot {
  final String city;
  final double tempC;
  final double feelsLikeC;
  final String condition;
  final double windKmh;
  final int humidity;
  final List<double> hourlyTemps;
  final List<String> hourlyTimes;
  final List<({String day, double max, double min, int code})> daily;

  const WeatherSnapshot({
    required this.city,
    required this.tempC,
    required this.feelsLikeC,
    required this.condition,
    required this.windKmh,
    required this.humidity,
    required this.hourlyTemps,
    required this.hourlyTimes,
    required this.daily,
  });
}

/// WP8.1 Weather Panorama fed by Open-Meteo.
class WeatherApp extends StatefulWidget {
  final WP81Palette palette;
  final ValueChanged<WeatherSnapshot>? onWeatherUpdated;

  const WeatherApp({
    super.key,
    required this.palette,
    this.onWeatherUpdated,
  });

  @override
  State<WeatherApp> createState() => _WeatherAppState();
}

class _WeatherAppState extends State<WeatherApp> {
  final List<WeatherPlace> _places = [
    const WeatherPlace('London', 51.5074, -0.1278),
    const WeatherPlace('New York', 40.7128, -74.0060),
    const WeatherPlace('Tokyo', 35.6762, 139.6503),
  ];
  int _selectedPlace = 0;
  WeatherSnapshot? _data;
  bool _loading = true;
  String? _error;
  final TextEditingController _searchCtrl = TextEditingController();
  List<WeatherPlace> _searchResults = [];

  @override
  void initState() {
    super.initState();
    _fetchWeather();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  static String _wmoText(int code) {
    if (code == 0) return 'Clear sky';
    if (code <= 3) return 'Partly cloudy';
    if (code <= 48) return 'Foggy';
    if (code <= 67) return 'Rain';
    if (code <= 77) return 'Snow';
    if (code <= 82) return 'Showers';
    return 'Thunderstorm';
  }

  Future<void> _fetchWeather() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final place = _places[_selectedPlace];
    try {
      final uri = Uri.parse(
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=${place.lat}&longitude=${place.lon}'
        '&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m'
        '&hourly=temperature_2m'
        '&daily=weather_code,temperature_2m_max,temperature_2m_min'
        '&timezone=auto&forecast_days=7',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) throw Exception('HTTP ${resp.statusCode}');
      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final cur = json['current'] as Map<String, dynamic>;
      final hourly = json['hourly'] as Map<String, dynamic>;
      final daily = json['daily'] as Map<String, dynamic>;

      final hTemps = (hourly['temperature_2m'] as List)
          .take(24)
          .map((e) => (e as num).toDouble())
          .toList();
      final hTimes = (hourly['time'] as List)
          .take(24)
          .map((e) => e.toString().substring(11, 16))
          .toList();

      final dDates = daily['time'] as List;
      final dMax = daily['temperature_2m_max'] as List;
      final dMin = daily['temperature_2m_min'] as List;
      final dCode = daily['weather_code'] as List;

      final dailyList = <({String day, double max, double min, int code})>[];
      for (int i = 0; i < dDates.length; i++) {
        final dt = DateTime.tryParse(dDates[i].toString()) ?? DateTime.now();
        dailyList.add((
          day: i == 0 ? 'Today' : DateFormat('EEE').format(dt),
          max: (dMax[i] as num).toDouble(),
          min: (dMin[i] as num).toDouble(),
          code: (dCode[i] as num).toInt(),
        ));
      }

      final snap = WeatherSnapshot(
        city: place.name,
        tempC: (cur['temperature_2m'] as num).toDouble(),
        feelsLikeC: (cur['apparent_temperature'] as num).toDouble(),
        condition: _wmoText((cur['weather_code'] as num).toInt()),
        windKmh: (cur['wind_speed_10m'] as num).toDouble(),
        humidity: (cur['relative_humidity_2m'] as num).toInt(),
        hourlyTemps: hTemps,
        hourlyTimes: hTimes,
        daily: dailyList,
      );

      if (mounted) {
        setState(() {
          _data = snap;
          _loading = false;
        });
        widget.onWeatherUpdated?.call(snap);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Unable to reach Open-Meteo ($e)';
        });
      }
    }
  }

  Future<void> _searchPlaces(String query) async {
    if (query.trim().length < 2) return;
    try {
      final uri = Uri.parse(
        'https://geocoding-api.open-meteo.com/v1/search?name=${Uri.encodeComponent(query)}&count=5',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body) as Map<String, dynamic>;
        final results = (json['results'] as List?) ?? [];
        if (mounted) {
          setState(() {
            _searchResults = results
                .map((r) => WeatherPlace(
                      '${r['name']}, ${r['country_code'] ?? ''}',
                      (r['latitude'] as num).toDouble(),
                      (r['longitude'] as num).toDouble(),
                    ))
                .toList();
          });
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return MetroPanorama(
      title: 'weather',
      sections: const ['now', 'hourly', 'daily', 'places'],
      palette: p,
      children: [
        _buildNow(p),
        _buildHourly(p),
        _buildDaily(p),
        _buildPlaces(p),
      ],
    );
  }

  Widget _buildNow(WP81Palette p) {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: p.accent));
    }
    if (_error != null || _data == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_error ?? 'No data', style: TextStyle(color: p.foregroundSubtle)),
          const SizedBox(height: 12),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: p.accent, foregroundColor: Colors.white),
            onPressed: _fetchWeather,
            child: const Text('retry'),
          ),
        ],
      );
    }
    final d = _data!;
    return ListView(
      children: [
        Text(
          d.city,
          style: TextStyle(
            fontFamily: 'SegoeUI',
            fontSize: 22,
            fontWeight: FontWeight.w400,
            color: p.accent,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${d.tempC.round()}°',
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 82,
                fontWeight: FontWeight.w300,
                height: 0.95,
                color: p.foreground,
              ),
            ),
            const SizedBox(width: 16),
            SvgPicture.asset(
              'assets/custom_icons_8/appbar.weather.sun.svg',
              width: 64,
              height: 64,
              colorFilter: ColorFilter.mode(p.foreground, BlendMode.srcIn),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          d.condition,
          style: TextStyle(
            fontFamily: 'SegoeUI',
            fontSize: 24,
            fontWeight: FontWeight.w300,
            color: p.foreground,
          ),
        ),
        const SizedBox(height: 22),
        _kv('Feels like', '${d.feelsLikeC.round()}°C', p),
        _kv('Humidity', '${d.humidity}%', p),
        _kv('Wind', '${d.windKmh.round()} km/h', p),
        if (d.daily.isNotEmpty)
          _kv('Today', 'H ${d.daily.first.max.round()}° / L ${d.daily.first.min.round()}°', p),
      ],
    );
  }

  Widget _kv(String k, String v, WP81Palette p) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(k, style: TextStyle(fontFamily: 'SegoeUI', fontSize: 16, color: p.foregroundSubtle)),
          const Spacer(),
          Text(v, style: TextStyle(fontFamily: 'SegoeUI', fontSize: 16, color: p.foreground)),
        ],
      ),
    );
  }

  Widget _buildHourly(WP81Palette p) {
    if (_data == null || _data!.hourlyTemps.isEmpty) {
      return Center(child: Text('No hourly data', style: TextStyle(color: p.foregroundSubtle)));
    }
    return ListView(
      children: [
        SizedBox(
          height: 160,
          child: CustomPaint(
            painter: _WeatherCurvePainter(
              temps: _data!.hourlyTemps.take(12).toList(),
              accent: p.accent,
              fg: p.foreground,
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (int i = 0; i < _data!.hourlyTemps.length; i += 2)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Text(_data!.hourlyTimes[i], style: TextStyle(color: p.foregroundSubtle, fontSize: 16)),
                const Spacer(),
                Text('${_data!.hourlyTemps[i].round()}°C', style: TextStyle(color: p.foreground, fontSize: 18)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildDaily(WP81Palette p) {
    if (_data == null) return const SizedBox();
    return ListView.builder(
      itemCount: _data!.daily.length,
      itemBuilder: (context, idx) {
        final item = _data!.daily[idx];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: 80,
                child: Text(item.day, style: TextStyle(fontSize: 18, color: p.foreground)),
              ),
              Expanded(
                child: Text(
                  _wmoText(item.code),
                  style: TextStyle(fontSize: 15, color: p.foregroundSubtle),
                ),
              ),
              Text(
                '${item.max.round()}° / ${item.min.round()}°',
                style: TextStyle(fontSize: 18, color: p.foreground),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPlaces(WP81Palette p) {
    return ListView(
      children: [
        TextField(
          controller: _searchCtrl,
          style: const TextStyle(color: Colors.black, fontFamily: 'SegoeUI'),
          decoration: p.fieldDecoration(hintText: 'search city...'),
          onSubmitted: _searchPlaces,
        ),
        const SizedBox(height: 10),
        for (final r in _searchResults)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(r.name, style: TextStyle(color: p.accent, fontSize: 18)),
            onTap: () {
              setState(() {
                _places.add(r);
                _selectedPlace = _places.length - 1;
                _searchResults.clear();
                _searchCtrl.clear();
              });
              _fetchWeather();
            },
          ),
        const SizedBox(height: 10),
        for (int i = 0; i < _places.length; i++)
          InkWell(
            onTap: () {
              setState(() => _selectedPlace = i);
              _fetchWeather();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Text(
                    _places[i].name,
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 22,
                      fontWeight: FontWeight.w300,
                      color: i == _selectedPlace ? p.accent : p.foreground,
                    ),
                  ),
                  const Spacer(),
                  if (_places.length > 1)
                    IconButton(
                      icon: Icon(Icons.close, size: 18, color: p.foregroundSubtle),
                      onPressed: () {
                        setState(() {
                          _places.removeAt(i);
                          if (_selectedPlace >= _places.length) _selectedPlace = 0;
                        });
                        _fetchWeather();
                      },
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _WeatherCurvePainter extends CustomPainter {
  final List<double> temps;
  final Color accent;
  final Color fg;

  _WeatherCurvePainter({required this.temps, required this.accent, required this.fg});

  @override
  void paint(Canvas canvas, Size size) {
    if (temps.length < 2) return;
    final minT = temps.reduce((a, b) => a < b ? a : b) - 2;
    final maxT = temps.reduce((a, b) => a > b ? a : b) + 2;
    final span = (maxT - minT) <= 0 ? 1.0 : (maxT - minT);

    final path = Path();
    final paint = Paint()
      ..color = accent
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < temps.length; i++) {
      final x = (i / (temps.length - 1)) * size.width;
      final y = size.height - ((temps[i] - minT) / span) * (size.height - 24) - 12;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 3.5, Paint()..color = fg);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_WeatherCurvePainter old) => old.temps != temps;
}
