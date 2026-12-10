import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../wp81_palette.dart';

class WP81MenuItem {
  final String label;
  final VoidCallback onTap;
  const WP81MenuItem(this.label, this.onTap);
}

/// Full-screen dimmed WP8.1 context menu.
class WP81ContextMenu extends StatelessWidget {
  final WP81Palette palette;
  final String? title;
  final List<WP81MenuItem> items;
  final VoidCallback onDismiss;

  const WP81ContextMenu({
    super.key,
    required this.palette,
    this.title,
    required this.items,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onDismiss,
      child: Container(
        color: Colors.black.withValues(alpha: 0.65),
        alignment: Alignment.center,
        child: GestureDetector(
          onTap: () {},
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 24),
            padding: const EdgeInsets.symmetric(vertical: 16),
            color: palette.chrome,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null && title!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 0, 22, 10),
                    child: Text(
                      title!,
                      style: TextStyle(
                        fontFamily: 'SegoeUI',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: palette.foregroundSubtle,
                      ),
                    ),
                  ),
                for (final item in items)
                  InkWell(
                    onTap: () {
                      onDismiss();
                      item.onTap();
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                      child: Text(
                        item.label,
                        style: TextStyle(
                          fontFamily: 'SegoeUI',
                          fontSize: 22,
                          fontWeight: FontWeight.w300,
                          color: palette.onChrome,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// WP8.1 20-colour accent / tile colour picker.
class WP81ColorPicker extends StatelessWidget {
  final WP81Palette palette;
  final Color? selectedColor;
  final ValueChanged<Color?> onPicked;
  final VoidCallback onDismiss;
  final bool allowDefault;

  const WP81ColorPicker({
    super.key,
    required this.palette,
    this.selectedColor,
    required this.onPicked,
    required this.onDismiss,
    this.allowDefault = true,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onDismiss,
      child: Container(
        color: palette.background.withValues(alpha: 0.94),
        padding: const EdgeInsets.fromLTRB(20, 48, 20, 24),
        child: GestureDetector(
          onTap: () {},
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'CHOOSE COLOUR',
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.0,
                  color: palette.foreground,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: WP81Palette.accents.length + (allowDefault ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (allowDefault && index == 0) {
                      final isSel = selectedColor == null;
                      return GestureDetector(
                        onTap: () {
                          onPicked(null);
                          onDismiss();
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: palette.accent,
                            border: isSel
                                ? Border.all(color: palette.foreground, width: 3)
                                : null,
                          ),
                          alignment: Alignment.bottomLeft,
                          padding: const EdgeInsets.all(6),
                          child: const Text(
                            'accent',
                            style: TextStyle(
                              fontFamily: 'SegoeUI',
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      );
                    }
                    final item = WP81Palette.accents[index - (allowDefault ? 1 : 0)];
                    final isSel = selectedColor?.value == item.color.value;
                    return GestureDetector(
                      onTap: () {
                        onPicked(item.color);
                        onDismiss();
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: item.color,
                          border: isSel
                              ? Border.all(color: palette.foreground, width: 3)
                              : null,
                        ),
                        alignment: Alignment.bottomLeft,
                        padding: const EdgeInsets.all(6),
                        child: Text(
                          item.name.toLowerCase(),
                          style: const TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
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
}

/// WP8.1 full-width top-band input / confirmation dialog.
class WP81InputDialog extends StatefulWidget {
  final WP81Palette palette;
  final String title;
  final String? initialValue;
  final String? hint;
  final String confirmLabel;
  final String cancelLabel;
  final ValueChanged<String> onConfirm;
  final VoidCallback onCancel;

  const WP81InputDialog({
    super.key,
    required this.palette,
    required this.title,
    this.initialValue,
    this.hint,
    this.confirmLabel = 'ok',
    this.cancelLabel = 'cancel',
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  State<WP81InputDialog> createState() => _WP81InputDialogState();
}

class _WP81InputDialogState extends State<WP81InputDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.6),
      alignment: Alignment.topCenter,
      child: Container(
        width: double.infinity,
        color: widget.palette.chrome,
        padding: const EdgeInsets.fromLTRB(20, 40, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 22,
                fontWeight: FontWeight.w300,
                color: widget.palette.onChrome,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              autofocus: true,
              style: const TextStyle(color: Colors.black, fontFamily: 'SegoeUI', fontSize: 16),
              decoration: widget.palette.fieldDecoration(hintText: widget.hint),
              onSubmitted: (v) => widget.onConfirm(v),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: widget.palette.onChrome,
                      side: BorderSide(color: widget.palette.onChrome, width: 2),
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: () => widget.onConfirm(_controller.text),
                    child: Text(widget.confirmLabel, style: const TextStyle(fontFamily: 'SegoeUI', fontSize: 16)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: widget.palette.onChrome,
                      side: BorderSide(color: widget.palette.onChrome, width: 2),
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: widget.onCancel,
                    child: Text(widget.cancelLabel, style: const TextStyle(fontFamily: 'SegoeUI', fontSize: 16)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// WP8.1 top toast banner.
class WP81Toast extends StatelessWidget {
  final WP81Palette palette;
  final String title;
  final String message;
  final VoidCallback? onTap;

  const WP81Toast({
    super.key,
    required this.palette,
    required this.title,
    required this.message,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        color: palette.accent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            if (message.isNotEmpty)
              Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 13,
                  color: Colors.white,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Metro icon picker browsing bundled `assets/custom_icons_8/*.svg`.
class WP81IconPicker extends StatefulWidget {
  final WP81Palette palette;
  final ValueChanged<String?> onPicked;
  final VoidCallback onDismiss;

  const WP81IconPicker({
    super.key,
    required this.palette,
    required this.onPicked,
    required this.onDismiss,
  });

  @override
  State<WP81IconPicker> createState() => _WP81IconPickerState();
}

class _WP81IconPickerState extends State<WP81IconPicker> {
  List<String> _icons = [];
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadAssetIcons();
  }

  Future<void> _loadAssetIcons() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final list = manifest
          .listAssets()
          .where((k) => k.startsWith('assets/custom_icons_8/') && k.endsWith('.svg'))
          .toList()
        ..sort();
      if (mounted) setState(() => _icons = list);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _query.isEmpty
        ? _icons
        : _icons.where((e) => e.toLowerCase().contains(_query.toLowerCase())).toList();

    return Container(
      color: widget.palette.background,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'choose icon',
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 28,
                    fontWeight: FontWeight.w300,
                    color: widget.palette.foreground,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  widget.onPicked(null);
                  widget.onDismiss();
                },
                child: Text(
                  'reset',
                  style: TextStyle(color: widget.palette.accent, fontSize: 16),
                ),
              ),
              TextButton(
                onPressed: widget.onDismiss,
                child: Text(
                  'cancel',
                  style: TextStyle(color: widget.palette.foreground, fontSize: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            style: const TextStyle(color: Colors.black, fontFamily: 'SegoeUI'),
            decoration: widget.palette.fieldDecoration(hintText: 'filter icons...'),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 5,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: filtered.length,
              itemBuilder: (context, idx) {
                final asset = filtered[idx];
                return InkWell(
                  onTap: () {
                    widget.onPicked(asset);
                    widget.onDismiss();
                  },
                  child: Container(
                    color: widget.palette.accent,
                    padding: const EdgeInsets.all(12),
                    child: SvgPicture.asset(
                      asset,
                      colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
