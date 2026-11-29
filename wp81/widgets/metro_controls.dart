import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../wp81_palette.dart';

/// Implemented by built-in Metro app states that handle back navigation internally
/// before the shell closes or switches away from the app.
abstract interface class MetroBackHandler {
  bool handleBack();
}

/// Authentic WP8.1 rectangular ToggleSwitch with On/Off label.
class MetroToggle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final WP81Palette palette;

  const MetroToggle({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontFamily: 'SegoeUI',
                fontSize: 19,
                fontWeight: FontWeight.w400,
                color: palette.foreground,
              ),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 13,
                  color: palette.foregroundSubtle,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  value ? 'On' : 'Off',
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 20,
                    fontWeight: FontWeight.w300,
                    color: palette.foreground,
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  width: 58,
                  height: 26,
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    border: Border.all(color: palette.foreground, width: 2),
                    color: palette.background,
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Container(
                          color: value ? palette.accent : Colors.transparent,
                        ),
                      ),
                      AnimatedAlign(
                        duration: const Duration(milliseconds: 140),
                        alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          width: 14,
                          height: 22,
                          color: palette.foreground,
                        ),
                      ),
                    ],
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




/// WP8.1 flat rectangular slider.
class MetroSlider extends StatelessWidget {
  final String title;
  final String? valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final WP81Palette palette;

  const MetroSlider({
    super.key,
    required this.title,
    this.valueLabel,
    required this.value,
    this.min = 0.0,
    this.max = 1.0,
    required this.onChanged,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 19,
                  color: palette.foreground,
                ),
              ),
              if (valueLabel != null)
                Text(
                  valueLabel!,
                  style: TextStyle(
                    fontFamily: 'SegoeUI',
                    fontSize: 15,
                    color: palette.foregroundSubtle,
                  ),
                ),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 4,
              activeTrackColor: palette.accent,
              inactiveTrackColor: palette.inactive,
              thumbColor: palette.foreground,
              thumbShape: const _RectSliderThumb(),
              overlayShape: SliderComponentShape.noOverlay,
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}




class _RectSliderThumb extends SliderComponentShape {
  const _RectSliderThumb();
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(12, 22);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final paint = Paint()..color = sliderTheme.thumbColor ?? Colors.white;
    context.canvas.drawRect(
      Rect.fromCenter(center: center, width: 10, height: 22),
      paint,
    );
  }
}

/// WP8.1 Panorama container: giant sweeping title + horizontally snapping sections.
class MetroPanorama extends StatefulWidget {
  final String title;
  final List<String> sections;
  final List<Widget> children;
  final WP81Palette palette;
  final ValueChanged<int>? onSectionChanged;
  final int initialSection;

  const MetroPanorama({
    super.key,
    required this.title,
    required this.sections,
    required this.children,
    required this.palette,
    this.onSectionChanged,
    this.initialSection = 0,
  });

  @override
  State<MetroPanorama> createState() => MetroPanoramaState();
}

class MetroPanoramaState extends State<MetroPanorama> {
  late final PageController _controller;
  final ScrollController _headerScrollCtrl = ScrollController();
  late final ValueNotifier<double> _pageNotifier;
  late List<GlobalKey> _sectionKeys;
  int _lastScrolledSection = 0;

  @override
  void initState() {
    super.initState();
    _pageNotifier = ValueNotifier<double>(widget.initialSection.toDouble());
    _lastScrolledSection = widget.initialSection;
    _sectionKeys = List.generate(widget.sections.length, (_) => GlobalKey());
    _controller = PageController(
      initialPage: widget.initialSection,
      viewportFraction: 0.92,
    )..addListener(() {
        _pageNotifier.value = _controller.page ?? 0;
      });
  }

  @override
  void didUpdateWidget(covariant MetroPanorama oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sections.length != widget.sections.length) {
      _sectionKeys = List.generate(widget.sections.length, (_) => GlobalKey());
    }
  }

  void _scrollHeaderToSection(int idx) {
    if (idx < 0 || idx >= _sectionKeys.length) return;
    _lastScrolledSection = idx;
    final ctx = _sectionKeys[idx].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void jumpToSection(int idx) {
    _controller.animateToPage(
      idx,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
    _scrollHeaderToSection(idx);
  }

  @override
  void dispose() {
    _controller.dispose();
    _headerScrollCtrl.dispose();
    _pageNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: widget.palette.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
            child: ValueListenableBuilder<double>(
              valueListenable: _pageNotifier,
              builder: (_, page, child) => Transform.translate(
                offset: Offset(-page * 64.0, 0),
                child: child,
              ),
              child: Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.visible,
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 52,
                  fontWeight: FontWeight.w300,
                  height: 1.05,
                  letterSpacing: -1.0,
                  color: widget.palette.foreground,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          // Section headers strip
          SizedBox(
            height: 36,
            child: ValueListenableBuilder<double>(
              valueListenable: _pageNotifier,
              builder: (_, page, __) {
                final activeIdx = page.round();
                return ListView.builder(
                  controller: _headerScrollCtrl,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  itemCount: widget.sections.length + 1,
                  itemBuilder: (context, i) {
                    if (i == widget.sections.length) {
                      return SizedBox(
                        width: MediaQuery.of(context).size.width * 0.75,
                      );
                    }
                    final active = (activeIdx == i);
                    return GestureDetector(
                      key: _sectionKeys[i],
                      onTap: () => jumpToSection(i),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 20),
                        child: Text(
                          widget.sections[i],
                          style: TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 24,
                            fontWeight: FontWeight.w300,
                            color: active
                                ? widget.palette.foreground
                                : widget.palette.foregroundSubtle,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: PageView.builder(
              controller: _controller,
              padEnds: false,
              onPageChanged: (idx) {
                if (idx != _lastScrolledSection) {
                  _scrollHeaderToSection(idx);
                }
                widget.onSectionChanged?.call(idx);
              },
              itemCount: widget.children.length,
              itemBuilder: (context, index) {
                return Padding(
                  padding: const EdgeInsets.only(left: 18, right: 12),
                  child: widget.children[index],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}




/// Command button descriptor for MetroAppBar.
class MetroCommand {
  final String label;
  final String? svgAsset;
  final IconData? icon;
  final VoidCallback onTap;

  const MetroCommand({
    required this.label,
    this.svgAsset,
    this.icon,
    required this.onTap,
  });
}

/// WP8.1 bottom ApplicationBar with circular icon buttons and expandable command labels.
class MetroAppBar extends StatefulWidget {
  final List<MetroCommand> primary;
  final List<MetroCommand> secondary;
  final WP81Palette palette;

  const MetroAppBar({
    super.key,
    required this.primary,
    this.secondary = const [],
    required this.palette,
  });

  @override
  State<MetroAppBar> createState() => _MetroAppBarState();
}

class _MetroAppBarState extends State<MetroAppBar> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: widget.palette.chrome,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 60,
            child: Row(
              children: [
                const Spacer(),
                for (final cmd in widget.primary) ...[
                  _CircleBarButton(command: cmd, palette: widget.palette),
                  const SizedBox(width: 22),
                ],
                const Spacer(),
                if (widget.secondary.isNotEmpty || widget.primary.isNotEmpty)
                  InkWell(
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: SizedBox(
                      width: 44,
                      height: 60,
                      child: Center(
                        child: Text(
                          '•••',
                          style: TextStyle(
                            color: widget.palette.onChrome,
                            fontSize: 16,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_expanded)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final cmd in [...widget.primary, ...widget.secondary])
                    InkWell(
                      onTap: () {
                        setState(() => _expanded = false);
                        cmd.onTap();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          cmd.label.toLowerCase(),
                          style: TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 20,
                            fontWeight: FontWeight.w300,
                            color: widget.palette.onChrome,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}




class _CircleBarButton extends StatelessWidget {
  final MetroCommand command;
  final WP81Palette palette;

  const _CircleBarButton({required this.command, required this.palette});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: command.onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: palette.onChrome, width: 2),
        ),
        child: Center(
          child: command.svgAsset != null
              ? SvgPicture.asset(
                  command.svgAsset!,
                  width: 20,
                  height: 20,
                  colorFilter: ColorFilter.mode(palette.onChrome, BlendMode.srcIn),
                )
              : Icon(command.icon ?? Icons.circle, size: 20, color: palette.onChrome),
        ),
      ),
    );
  }
}

/// Material 3 Expressive wavy seek bar for music playback.
class WavySeekBar extends StatefulWidget {
  final double value;
  final bool isPlaying;
  final Color activeColor;
  final Color inactiveColor;
  final bool enabled;
  final double height;
  final double strokeWidth;
  final double waveAmplitude;
  final double thumbHeight;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  const WavySeekBar({
    super.key,
    required this.value,
    required this.isPlaying,
    required this.activeColor,
    required this.inactiveColor,
    required this.enabled,
    this.height = 22.0,
    this.strokeWidth = 1.8,
    this.waveAmplitude = 2.2,
    this.thumbHeight = 12.0,
    required this.onChanged,
    required this.onChangeEnd,
  });

  @override
  State<WavySeekBar> createState() => _WavySeekBarState();
}

class _WavySeekBarState extends State<WavySeekBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _waveCtrl;
  double? _dragValue;

  @override
  void initState() {
    super.initState();
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.isPlaying) _waveCtrl.repeat();
  }

  @override
  void didUpdateWidget(covariant WavySeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_waveCtrl.isAnimating) {
      _waveCtrl.repeat();
    } else if (!widget.isPlaying && _waveCtrl.isAnimating) {
      _waveCtrl.stop();
    }
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    super.dispose();
  }

  double _fractionFor(Offset localPos, double width) {
    if (width <= 0) return 0.0;
    return (localPos.dx / width).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final v = (_dragValue ?? widget.value).clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.enabled
              ? (d) => widget.onChangeEnd(_fractionFor(d.localPosition, w))
              : null,
          onHorizontalDragStart: widget.enabled
              ? (d) {
                  final f = _fractionFor(d.localPosition, w);
                  setState(() => _dragValue = f);
                  widget.onChanged(f);
                }
              : null,
          onHorizontalDragUpdate: widget.enabled
              ? (d) {
                  final f = _fractionFor(d.localPosition, w);
                  setState(() => _dragValue = f);
                  widget.onChanged(f);
                }
              : null,
          onHorizontalDragEnd: widget.enabled
              ? (_) {
                  final f = _dragValue ?? widget.value;
                  setState(() => _dragValue = null);
                  widget.onChangeEnd(f);
                }
              : null,
          child: SizedBox(
            height: widget.height,
            width: double.infinity,
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _waveCtrl,
                builder: (_, __) => CustomPaint(
                  painter: _WavySeekPainter(
                    value: v,
                    phase: _waveCtrl.value * 2 * math.pi,
                    amplitude: widget.isPlaying ? widget.waveAmplitude : 0.0,
                    strokeWidth: widget.strokeWidth,
                    thumbHeight: widget.thumbHeight,
                    activeColor: widget.activeColor,
                    inactiveColor: widget.inactiveColor,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WavySeekPainter extends CustomPainter {
  final double value;
  final double phase;
  final double amplitude;
  final double strokeWidth;
  final double thumbHeight;
  final Color activeColor;
  final Color inactiveColor;

  _WavySeekPainter({
    required this.value,
    required this.phase,
    required this.amplitude,
    required this.strokeWidth,
    required this.thumbHeight,
    required this.activeColor,
    required this.inactiveColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final activeX = (size.width * value).clamp(0.0, size.width);

    final inactivePaint = Paint()
      ..color = inactiveColor
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (activeX < size.width) {
      canvas.drawLine(
        Offset(activeX, cy),
        Offset(size.width, cy),
        inactivePaint,
      );
    }

    final activePaint = Paint()
      ..color = activeColor
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (activeX > 0.5) {
      if (amplitude <= 0.05) {
        canvas.drawLine(Offset(0, cy), Offset(activeX, cy), activePaint);
      } else {
        final path = Path();
        const double wavelength = 18.0;
        const double k = (2 * math.pi) / wavelength;
        path.moveTo(0, cy + amplitude * math.sin(phase));
        for (double x = 2.0; x <= activeX; x += 2.0) {
          path.lineTo(x, cy + amplitude * math.sin(x * k - phase));
        }
        path.lineTo(activeX, cy + amplitude * math.sin(activeX * k - phase));
        canvas.drawPath(path, activePaint);
      }
    }

    final thumbPaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(activeX, cy),
          width: 3.0,
          height: thumbHeight,
        ),
        const Radius.circular(1.5),
      ),
      thumbPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _WavySeekPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.phase != phase ||
      oldDelegate.amplitude != amplitude ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.thumbHeight != thumbHeight ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.inactiveColor != inactiveColor;
}
