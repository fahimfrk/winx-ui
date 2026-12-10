import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../wp81/wp81_palette.dart';

class CortanaMessage {
  final String text;
  final bool isUser;
  const CortanaMessage(this.text, this.isUser);
}

/// WP8.1 Cortana assistant with animated concentric ring, chat UI, and local command parser.
class CortanaApp extends StatefulWidget {
  final WP81Palette palette;
  final ValueChanged<String> onOpenAppByName;
  final ValueChanged<String> onSearchWeb;

  const CortanaApp({
    super.key,
    required this.palette,
    required this.onOpenAppByName,
    required this.onSearchWeb,
  });

  @override
  State<CortanaApp> createState() => _CortanaAppState();
}

class _CortanaAppState extends State<CortanaApp> with SingleTickerProviderStateMixin {
  late final AnimationController _ringCtrl;
  final TextEditingController _inputCtrl = TextEditingController();
  final List<CortanaMessage> _messages = [
    const CortanaMessage("Hi! I'm Cortana. Ask me to open an app, check the time, or search the web.", false),
  ];
  bool _listeningSong = false;

  @override
  void initState() {
    super.initState();
    _ringCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void dispose() {
    _ringCtrl.dispose();
    _inputCtrl.dispose();
    super.dispose();
  }

  void _handleQuery(String raw) {
    final q = raw.trim();
    if (q.isEmpty) return;
    _inputCtrl.clear();
    setState(() => _messages.add(CortanaMessage(q, true)));

    final low = q.toLowerCase();
    String reply;
    if (low.startsWith('open ')) {
      final target = q.substring(5).trim();
      reply = 'Opening $target...';
      widget.onOpenAppByName(target);
    } else if (low.contains('time')) {
      final now = DateTime.now();
      reply = 'It is ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}.';
    } else if (low.contains('weather')) {
      reply = 'Opening Weather...';
      widget.onOpenAppByName('weather');
    } else if (low.contains('news')) {
      reply = 'Opening News...';
      widget.onOpenAppByName('news');
    } else {
      reply = 'Searching the web for "$q"...';
      widget.onSearchWeb(q);
    }

    setState(() => _messages.add(CortanaMessage(reply, false)));
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return Container(
      color: p.background,
      child: Column(
        children: [
          const SizedBox(height: 18),
          // Animated Cortana Ring
          AnimatedBuilder(
            animation: _ringCtrl,
            builder: (context, _) {
              final pulse = 0.85 + 0.15 * math.sin(_ringCtrl.value * 2 * math.pi);
              return SizedBox(
                width: 84,
                height: 84,
                child: CustomPaint(
                  painter: _CortanaRingPainter(
                    accent: p.accent,
                    pulse: pulse,
                    listening: _listeningSong,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          Text(
            _listeningSong ? 'listening for music...' : 'what can I help with?',
            style: TextStyle(fontFamily: 'SegoeUI', fontSize: 20, fontWeight: FontWeight.w300, color: p.foreground),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              itemCount: _messages.length,
              itemBuilder: (_, idx) {
                final m = _messages[idx];
                return Align(
                  alignment: m.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.all(12),
                    color: m.isUser ? p.accent : p.chrome,
                    child: Text(
                      m.text,
                      style: TextStyle(
                        fontFamily: 'SegoeUI',
                        fontSize: 15,
                        color: m.isUser ? Colors.white : p.onChrome,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            color: p.chrome,
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(
                    Icons.music_note,
                    color: _listeningSong ? p.accent : p.onChrome,
                  ),
                  tooltip: 'Identify song',
                  onPressed: () {
                    setState(() => _listeningSong = !_listeningSong);
                    if (_listeningSong) {
                      Future.delayed(const Duration(seconds: 2), () {
                        if (mounted && _listeningSong) {
                          setState(() {
                            _listeningSong = false;
                            _messages.add(const CortanaMessage(
                              'Song recognition requires microphone audio capture on Android.',
                              false,
                            ));
                          });
                        }
                      });
                    }
                  },
                ),
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    style: const TextStyle(color: Colors.black, fontFamily: 'SegoeUI'),
                    decoration: p.fieldDecoration(hintText: 'ask Cortana...'),
                    onSubmitted: _handleQuery,
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.send, color: p.accent),
                  onPressed: () => _handleQuery(_inputCtrl.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CortanaRingPainter extends CustomPainter {
  final Color accent;
  final double pulse;
  final bool listening;

  _CortanaRingPainter({required this.accent, required this.pulse, required this.listening});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final outerR = (size.width / 2 - 4) * pulse;
    final innerR = outerR * 0.62;

    canvas.drawCircle(
      c,
      outerR,
      Paint()
        ..color = accent.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
    canvas.drawCircle(
      c,
      innerR,
      Paint()
        ..color = listening ? Colors.white : accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
  }

  @override
  bool shouldRepaint(_CortanaRingPainter old) =>
      old.pulse != pulse || old.listening != listening || old.accent != accent;
}
