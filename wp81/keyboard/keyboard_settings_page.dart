import 'package:flutter/material.dart';
import '../widgets/metro_controls.dart';
import '../wp81_palette.dart';
import '../wp81_settings.dart';

/// WP8.1 Keyboard settings page (22 layouts, haptics, sounds, autocorrect, GIPHY key, height).
class KeyboardSettingsPage extends StatefulWidget {
  final WP81Settings settings;
  final WP81Palette palette;
  final VoidCallback onBack;

  const KeyboardSettingsPage({
    super.key,
    required this.settings,
    required this.palette,
    required this.onBack,
  });

  @override
  State<KeyboardSettingsPage> createState() => _KeyboardSettingsPageState();
}

class _KeyboardSettingsPageState extends State<KeyboardSettingsPage> {
  static const List<(String, String)> _layouts = [
    ('en', 'English (QWERTY)'),
    ('en_uk', 'English (UK)'),
    ('de', 'Deutsch (QWERTZ)'),
    ('fr', 'Français (AZERTY)'),
    ('es', 'Español'),
    ('it', 'Italiano'),
    ('pt', 'Português'),
    ('nl', 'Nederlands'),
    ('sv', 'Svenska'),
    ('no', 'Norsk'),
    ('da', 'Dansk'),
    ('fi', 'Suomi'),
    ('pl', 'Polski'),
    ('cs', 'Čeština'),
    ('hr', 'Hrvatski'),
    ('sr_latn', 'Srpski'),
    ('tr', 'Türkçe'),
    ('el', 'Ελληνικά (Greek)'),
    ('ru', 'Русский (Cyrillic)'),
    ('uk', 'Українська'),
    ('bg', 'Български'),
    ('mk', 'Македонски'),
  ];

  late final TextEditingController _giphyCtrl;

  @override
  void initState() {
    super.initState();
    _giphyCtrl = TextEditingController(text: widget.settings.kbGiphyKey);
  }

  @override
  void dispose() {
    _giphyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final s = widget.settings;

    return Container(
      color: p.background,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          GestureDetector(
            onTap: widget.onBack,
            child: Row(
              children: [
                Icon(Icons.arrow_back, size: 16, color: p.accent),
                const SizedBox(width: 6),
                Text('SETTINGS', style: TextStyle(color: p.accent, fontWeight: FontWeight.w600, fontSize: 13)),
              ],
            ),
          ),
          Text(
            'keyboard',
            style: TextStyle(fontFamily: 'SegoeUI', fontSize: 40, fontWeight: FontWeight.w300, color: p.foreground),
          ),
          const SizedBox(height: 12),
          MetroToggle(
            title: 'Key vibration',
            value: s.kbHaptics,
            onChanged: (v) => s.setKeyboardSettings(haptics: v),
            palette: p,
          ),
          MetroToggle(
            title: 'Key click sound',
            value: s.kbSounds,
            onChanged: (v) => s.setKeyboardSettings(sounds: v),
            palette: p,
          ),
          MetroToggle(
            title: 'Autocorrect & suggestions',
            value: s.kbAutocorrect,
            onChanged: (v) => s.setKeyboardSettings(autocorrect: v),
            palette: p,
          ),
          MetroSlider(
            title: 'Key height',
            valueLabel: '${(s.kbHeightScale * 100).round()}%',
            value: s.kbHeightScale,
            min: 0.75,
            max: 1.3,
            onChanged: (v) => s.setKeyboardSettings(heightScale: v),
            palette: p,
          ),
          const SizedBox(height: 12),
          Text('GIPHY API key (optional)', style: TextStyle(fontSize: 16, color: p.foreground)),
          const SizedBox(height: 6),
          TextField(
            controller: _giphyCtrl,
            style: const TextStyle(color: Colors.black),
            decoration: p.fieldDecoration(hintText: 'paste GIPHY key'),
            onChanged: (v) => s.setKeyboardSettings(giphyKey: v.trim()),
          ),
          const SizedBox(height: 18),
          Text('Language layout', style: TextStyle(fontSize: 19, color: p.foreground)),
          const SizedBox(height: 8),
          for (final l in _layouts)
            InkWell(
              onTap: () => s.setKeyboardSettings(layout: l.$1),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      s.kbLayout == l.$1 ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: s.kbLayout == l.$1 ? p.accent : p.foregroundSubtle,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Text(l.$2, style: TextStyle(fontSize: 17, color: p.foreground)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
