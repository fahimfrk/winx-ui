import 'package:flutter/material.dart';
import '../../services/platform_bridge.dart';
import '../../wp81/widgets/metro_controls.dart';
import '../../wp81/wp81_palette.dart';

/// WP8.1 Phone Panorama (history, speed dial, keypad + In-Call screen).
class PhoneApp extends StatefulWidget {
  final WP81Palette palette;
  final String? initialNumber;

  const PhoneApp({super.key, required this.palette, this.initialNumber});

  @override
  State<PhoneApp> createState() => _PhoneAppState();
}

class _PhoneAppState extends State<PhoneApp> {
  String _dial = '';
  List<Map<String, dynamic>> _logs = [
    {'name': 'Alice Lind', 'number': '+1 555 0101', 'type': 'outgoing', 'time': '14:22'},
    {'name': 'Marcus Jensen', 'number': '+1 555 0142', 'type': 'missed', 'time': 'Yesterday'},
  ];
  String? _activeCallNumber;
  bool _muted = false;
  bool _speaker = false;
  bool _onHold = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialNumber != null) _dial = widget.initialNumber!;
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    final deviceLogs = await PlatformBridge.getCallLogs();
    if (deviceLogs.isNotEmpty && mounted) {
      setState(() => _logs = deviceLogs);
    }
  }

  void _call(String number) {
    if (number.trim().isEmpty) return;
    PlatformBridge.placeCall(number.trim());
    setState(() => _activeCallNumber = number.trim());
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    if (_activeCallNumber != null) return _buildInCall(p);

    return MetroPanorama(
      title: 'phone',
      sections: const ['keypad', 'history', 'speed dial'],
      palette: p,
      children: [
        _buildKeypad(p),
        _buildHistory(p),
        _buildSpeedDial(p),
      ],
    );
  }

  Widget _buildKeypad(WP81Palette p) {
    const keys = [
      ('1', ''), ('2', 'ABC'), ('3', 'DEF'),
      ('4', 'GHI'), ('5', 'JKL'), ('6', 'MNO'),
      ('7', 'PQRS'), ('8', 'TUV'), ('9', 'WXYZ'),
      ('*', ''), ('0', '+'), ('#', ''),
    ];
    return Column(
      children: [
        Container(
          height: 54,
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _dial,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 32,
                    fontWeight: FontWeight.w300,
                    color: p.foreground,
                  ),
                ),
              ),
              if (_dial.isNotEmpty)
                IconButton(
                  icon: Icon(Icons.backspace_outlined, color: p.foreground),
                  onPressed: () => setState(() => _dial = _dial.substring(0, _dial.length - 1)),
                ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 1.5,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemCount: keys.length,
            itemBuilder: (_, idx) {
              final k = keys[idx];
              return Material(
                color: p.chrome,
                child: InkWell(
                  onTap: () => setState(() => _dial += k.$1),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        k.$1,
                        style: TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 26,
                          fontWeight: FontWeight.w300,
                          color: p.onChrome,
                        ),
                      ),
                      if (k.$2.isNotEmpty)
                        Text(
                          k.$2,
                          style: TextStyle(fontFamily: 'SegoeUI', fontSize: 10, color: p.foregroundSubtle),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: p.accent,
              foregroundColor: Colors.white,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
            ),
            icon: const Icon(Icons.call),
            label: const Text('call', style: TextStyle(fontSize: 18)),
            onPressed: () => _call(_dial),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildHistory(WP81Palette p) {
    return ListView.separated(
      itemCount: _logs.length,
      separatorBuilder: (_, __) => Divider(color: p.inactive),
      itemBuilder: (_, idx) {
        final item = _logs[idx];
        final isMissed = item['type'] == 'missed';
        return InkWell(
          onTap: () => _call(item['number']?.toString() ?? ''),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['name']?.toString() ?? item['number']?.toString() ?? '',
                        style: TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 20,
                          fontWeight: FontWeight.w300,
                          color: isMissed ? const Color(0xFFE51400) : p.foreground,
                        ),
                      ),
                      Text(
                        '${item['type']} • ${item['time']}',
                        style: TextStyle(fontSize: 13, color: p.foregroundSubtle),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.call, color: p.accent),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSpeedDial(WP81Palette p) {
    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      children: [
        for (final log in _logs.take(4))
          InkWell(
            onTap: () => _call(log['number']?.toString() ?? ''),
            child: Container(
              color: p.accent,
              padding: const EdgeInsets.all(12),
              alignment: Alignment.bottomLeft,
              child: Text(
                log['name']?.toString() ?? '',
                style: const TextStyle(fontFamily: 'SegoeUI', fontSize: 18, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildInCall(WP81Palette p) {
    return Container(
      color: p.background,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),
          Text('calling...', style: TextStyle(color: p.accent, fontSize: 16)),
          const SizedBox(height: 6),
          Text(
            _activeCallNumber!,
            style: TextStyle(fontFamily: 'SegoeUI', fontSize: 36, fontWeight: FontWeight.w300, color: p.foreground),
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _inCallToggle('mute', Icons.mic_off, _muted, () => setState(() => _muted = !_muted), p),
              _inCallToggle('speaker', Icons.volume_up, _speaker, () => setState(() => _speaker = !_speaker), p),
              _inCallToggle('hold', Icons.pause, _onHold, () => setState(() => _onHold = !_onHold), p),
            ],
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE51400),
                foregroundColor: Colors.white,
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
              ),
              onPressed: () => setState(() => _activeCallNumber = null),
              child: const Text('end call', style: TextStyle(fontSize: 18)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _inCallToggle(String label, IconData icon, bool active, VoidCallback onTap, WP81Palette p) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 82,
        height: 74,
        color: active ? p.accent : p.chrome,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: active ? Colors.white : p.onChrome),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(color: active ? Colors.white : p.onChrome, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
