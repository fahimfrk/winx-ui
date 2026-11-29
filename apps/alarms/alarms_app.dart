import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import '../../wp81/widgets/metro_controls.dart';
import '../../wp81/wp81_palette.dart';

class AlarmEntry {
  final String id;
  int hour;
  int minute;
  String label;
  bool enabled;
  String soundAsset;

  AlarmEntry({
    required this.id,
    required this.hour,
    required this.minute,
    this.label = 'Alarm',
    this.enabled = true,
    this.soundAsset = 'sounds/alarm01.mp3',
  });

  String get formatted => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

/// WP8.1 Alarms, Stopwatch & Countdown Timer Panorama.
class AlarmsApp extends StatefulWidget {
  final WP81Palette palette;
  final ValueChanged<String?>? onNextAlarmChanged;

  const AlarmsApp({
    super.key,
    required this.palette,
    this.onNextAlarmChanged,
  });

  @override
  State<AlarmsApp> createState() => _AlarmsAppState();
}

class _AlarmsAppState extends State<AlarmsApp> {
  final List<AlarmEntry> _alarms = [
    AlarmEntry(id: '1', hour: 7, minute: 0, label: 'Wake up', enabled: false),
    AlarmEntry(id: '2', hour: 8, minute: 30, label: 'Work', enabled: false),
  ];

  // Stopwatch
  final Stopwatch _sw = Stopwatch();
  Timer? _swTimer;
  final List<String> _laps = [];

  // Countdown
  int _timerSeconds = 300;
  int _remainingSeconds = 300;
  bool _timerRunning = false;
  Timer? _cdTimer;
  final AudioPlayer _player = AudioPlayer();

  @override
  void dispose() {
    _swTimer?.cancel();
    _cdTimer?.cancel();
    _player.dispose();
    super.dispose();
  }

  void _notifyNextAlarm() {
    final active = _alarms.where((a) => a.enabled).toList();
    widget.onNextAlarmChanged?.call(active.isEmpty ? null : 'Alarm ${active.first.formatted}');
  }

  String _fmtDuration(int ms) {
    final s = ms ~/ 1000;
    final m = (s ~/ 60) % 60;
    final h = s ~/ 3600;
    final cs = (ms % 1000) ~/ 10;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}.${cs.toString().padLeft(2, '0')}';
  }

  void _startStopStopwatch() {
    if (_sw.isRunning) {
      _sw.stop();
      _swTimer?.cancel();
    } else {
      _sw.start();
      _swTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
        if (mounted) setState(() {});
      });
    }
    setState(() {});
  }

  void _startStopCountdown() {
    if (_timerRunning) {
      _cdTimer?.cancel();
      setState(() => _timerRunning = false);
    } else {
      setState(() => _timerRunning = true);
      _cdTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {
          if (_remainingSeconds > 0) {
            _remainingSeconds--;
          } else {
            _cdTimer?.cancel();
            _timerRunning = false;
            _player.play(AssetSource('sounds/alarm01.mp3'));
          }
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return MetroPanorama(
      title: 'alarms',
      sections: const ['alarms', 'stopwatch', 'timer'],
      palette: p,
      children: [
        _buildAlarms(p),
        _buildStopwatch(p),
        _buildCountdown(p),
      ],
    );
  }

  Widget _buildAlarms(WP81Palette p) {
    return ListView(
      children: [
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: p.accent,
            foregroundColor: Colors.white,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          ),
          icon: const Icon(Icons.add),
          label: const Text('new alarm'),
          onPressed: () async {
            final picked = await showTimePicker(
              context: context,
              initialTime: TimeOfDay.now(),
            );
            if (picked != null) {
              setState(() {
                _alarms.add(AlarmEntry(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  hour: picked.hour,
                  minute: picked.minute,
                ));
              });
              _notifyNextAlarm();
            }
          },
        ),
        const SizedBox(height: 12),
        for (final a in _alarms)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.formatted,
                        style: TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 34,
                          fontWeight: FontWeight.w300,
                          color: p.foreground,
                        ),
                      ),
                      Text(
                        a.label,
                        style: TextStyle(fontFamily: 'SegoeUI', fontSize: 14, color: p.foregroundSubtle),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: a.enabled,
                  activeColor: p.accent,
                  onChanged: (v) {
                    setState(() => a.enabled = v);
                    _notifyNextAlarm();
                  },
                ),
                IconButton(
                  icon: Icon(Icons.delete_outline, color: p.foregroundSubtle),
                  onPressed: () {
                    setState(() => _alarms.remove(a));
                    _notifyNextAlarm();
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildStopwatch(WP81Palette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(
          _fmtDuration(_sw.elapsedMilliseconds),
          style: TextStyle(
            fontFamily: 'SegoeUI',
            fontSize: 44,
            fontWeight: FontWeight.w300,
            color: p.foreground,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: Colors.white,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
              ),
              onPressed: _startStopStopwatch,
              child: Text(_sw.isRunning ? 'stop' : 'start'),
            ),
            const SizedBox(width: 10),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: p.foreground,
                side: BorderSide(color: p.foreground, width: 2),
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
              ),
              onPressed: () {
                setState(() {
                  if (_sw.isRunning) {
                    _laps.insert(0, _fmtDuration(_sw.elapsedMilliseconds));
                  } else {
                    _sw.reset();
                    _laps.clear();
                  }
                });
              },
              child: Text(_sw.isRunning ? 'lap' : 'reset'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Expanded(
          child: ListView.builder(
            itemCount: _laps.length,
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                'Lap ${_laps.length - i}   ${_laps[i]}',
                style: TextStyle(fontFamily: 'SegoeUI', fontSize: 16, color: p.foregroundSubtle),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCountdown(WP81Palette p) {
    final m = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_remainingSeconds % 60).toString().padLeft(2, '0');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text(
          '$m:$s',
          style: TextStyle(
            fontFamily: 'SegoeUI',
            fontSize: 58,
            fontWeight: FontWeight.w300,
            color: p.foreground,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            for (final mins in [1, 3, 5, 10, 15])
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.foreground,
                  side: BorderSide(color: p.inactive, width: 1.5),
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                ),
                onPressed: _timerRunning
                    ? null
                    : () => setState(() {
                          _timerSeconds = mins * 60;
                          _remainingSeconds = _timerSeconds;
                        }),
                child: Text('${mins}m'),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: Colors.white,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
              ),
              onPressed: _startStopCountdown,
              child: Text(_timerRunning ? 'pause' : 'start'),
            ),
            const SizedBox(width: 10),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: p.foreground,
                side: BorderSide(color: p.foreground, width: 2),
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
              ),
              onPressed: () {
                _cdTimer?.cancel();
                setState(() {
                  _timerRunning = false;
                  _remainingSeconds = _timerSeconds;
                });
              },
              child: const Text('reset'),
            ),
          ],
        ),
      ],
    );
  }
}
