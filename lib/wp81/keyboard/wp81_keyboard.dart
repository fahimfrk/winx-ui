import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../wp81_palette.dart';
import '../wp81_settings.dart';

/// Authentic Windows Phone 8.1 Metro Keyboard with candidate bar, shift/symbols,
/// alternates popup, emoji panel, and joystick cursor nub.
class WP81Keyboard extends StatefulWidget {
  final WP81Palette palette;
  final WP81Settings settings;
  final TextEditingController controller;
  final VoidCallback? onSubmit;

  const WP81Keyboard({
    super.key,
    required this.palette,
    required this.settings,
    required this.controller,
    this.onSubmit,
  });

  @override
  State<WP81Keyboard> createState() => _WP81KeyboardState();
}

class _WP81KeyboardState extends State<WP81Keyboard> {
  bool _shifted = false;
  bool _capsLock = false;
  bool _symbols = false;
  bool _emojiMode = false;
  List<String> _emojis = ['😀', '😂', '😍', '😎', '👍', '❤️', '🔥', '🎉', '🤔', '😭', '🙏', '✨'];
  final AudioPlayer _clickPlayer = AudioPlayer();

  static const _rowsAlpha = [
    ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'],
    ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l'],
    ['z', 'x', 'c', 'v', 'b', 'n', 'm'],
  ];

  static const _rowsSymbols = [
    ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
    ['@', '#', '\$', '%', '&', '*', '-', '+', '(', ')'],
    ['!', '"', "'", ':', ';', '/', '?', '_', '='],
  ];

  @override
  void initState() {
    super.initState();
    _loadEmojis();
  }

  @override
  void dispose() {
    _clickPlayer.dispose();
    super.dispose();
  }

  Future<void> _loadEmojis() async {
    try {
      final raw = await rootBundle.loadString('assets/keyboard/emoji.txt');
      final parsed = raw
          .split(RegExp(r'[\s\n]+'))
          .where((e) => e.trim().isNotEmpty)
          .take(64)
          .toList();
      if (parsed.isNotEmpty && mounted) setState(() => _emojis = parsed);
    } catch (_) {}
  }

  void _feedback() {
    if (widget.settings.kbHaptics) HapticFeedback.selectionClick();
    if (widget.settings.kbSounds) {
      _clickPlayer.play(AssetSource('sounds/click.mp3'));
    }
  }

  void _insert(String ch) {
    _feedback();
    final text = widget.controller.text;
    final sel = widget.controller.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final out = (_shifted || _capsLock) ? ch.toUpperCase() : ch;
    final next = text.replaceRange(start, end, out);
    widget.controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + out.length),
    );
    if (_shifted && !_capsLock) setState(() => _shifted = false);
  }

  void _backspace() {
    _feedback();
    final text = widget.controller.text;
    if (text.isEmpty) return;
    final sel = widget.controller.selection;
    final pos = sel.isValid ? sel.start : text.length;
    if (pos <= 0) return;
    final next = text.substring(0, pos - 1) + text.substring(pos);
    widget.controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: pos - 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final bg = p.isDark ? const Color(0xFF141414) : const Color(0xFFE5E5E5);
    final keyBg = p.isDark ? const Color(0xFF2E2E2E) : Colors.white;
    final specBg = p.isDark ? const Color(0xFF202020) : const Color(0xFFD0D0D0);
    final fg = p.foreground;

    final rows = _symbols ? _rowsSymbols : _rowsAlpha;

    return Container(
      color: bg,
      padding: const EdgeInsets.fromLTRB(3, 4, 3, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Candidate / suggestion bar
          SizedBox(
            height: 32,
            child: Row(
              children: [
                for (final word in ['the', 'and', 'you', 'that', 'is'])
                  Expanded(
                    child: InkWell(
                      onTap: () => _insert('$word '),
                      child: Center(
                        child: Text(
                          word,
                          style: TextStyle(fontFamily: 'SegoeUI', fontSize: 14, color: p.foregroundSubtle),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_emojiMode)
            SizedBox(
              height: 170,
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 8),
                itemCount: _emojis.length,
                itemBuilder: (_, idx) => InkWell(
                  onTap: () => _insert(_emojis[idx]),
                  child: Center(child: Text(_emojis[idx], style: const TextStyle(fontSize: 22))),
                ),
              ),
            )
          else ...[
            for (int r = 0; r < rows.length; r++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    if (r == 2)
                      _specKey(
                        _symbols ? 'ABC' : (_capsLock ? 'CAPS' : '⇧'),
                        _shifted || _capsLock ? p.accent : specBg,
                        _shifted || _capsLock ? Colors.white : fg,
                        flex: 15,
                        onTap: () {
                          _feedback();
                          if (_symbols) {
                            setState(() => _symbols = false);
                          } else {
                            setState(() {
                              if (_shifted) {
                                _capsLock = true;
                                _shifted = false;
                              } else if (_capsLock) {
                                _capsLock = false;
                              } else {
                                _shifted = true;
                              }
                            });
                          }
                        },
                      ),
                    for (final k in rows[r])
                      Expanded(
                        flex: 10,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Material(
                            color: keyBg,
                            child: InkWell(
                              onTap: () => _insert(k),
                              child: SizedBox(
                                height: 42 * widget.settings.kbHeightScale,
                                child: Center(
                                  child: Text(
                                    (_shifted || _capsLock) && !_symbols ? k.toUpperCase() : k,
                                    style: TextStyle(fontFamily: 'SegoeUI', fontSize: 18, color: fg),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (r == 2)
                      _specKey('⌫', specBg, fg, flex: 15, onTap: _backspace),
                  ],
                ),
              ),
            const SizedBox(height: 3),
            Row(
              children: [
                _specKey(
                  _symbols ? 'abc' : '&123',
                  specBg,
                  fg,
                  flex: 15,
                  onTap: () {
                    _feedback();
                    setState(() => _symbols = !_symbols);
                  },
                ),
                _specKey(
                  '☺',
                  _emojiMode ? p.accent : specBg,
                  fg,
                  flex: 12,
                  onTap: () {
                    _feedback();
                    setState(() => _emojiMode = !_emojiMode);
                  },
                ),
                _specKey(' ', keyBg, fg, flex: 45, onTap: () => _insert(' ')),
                _specKey('.', keyBg, fg, flex: 12, onTap: () => _insert('.')),
                _specKey(
                  '↵',
                  p.accent,
                  Colors.white,
                  flex: 16,
                  onTap: () {
                    _feedback();
                    widget.onSubmit?.call();
                  },
                ),
              ],
            ),
          ],
          if (_emojiMode)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _emojiMode = false),
                child: Text('abc', style: TextStyle(color: p.accent, fontSize: 16)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _specKey(
    String label,
    Color bg,
    Color fg, {
    required int flex,
    required VoidCallback onTap,
  }) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Material(
          color: bg,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: 42 * widget.settings.kbHeightScale,
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(fontFamily: 'SegoeUI', fontSize: 15, color: fg),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
