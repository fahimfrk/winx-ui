import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../wp81/wp81_palette.dart';

/// Windows Phone 8.1 Calculator (Standard + Scientific).
class CalculatorApp extends StatefulWidget {
  final WP81Palette palette;
  const CalculatorApp({super.key, required this.palette});

  @override
  State<CalculatorApp> createState() => _CalculatorAppState();
}

class _CalculatorAppState extends State<CalculatorApp> {
  String _display = '0';
  String _history = '';
  double? _accumulator;
  String? _pendingOp;
  bool _freshInput = true;
  double _memory = 0;
  bool _scientific = false;

  void _pressDigit(String d) {
    setState(() {
      if (_freshInput || _display == '0' || _display == 'Error') {
        _display = d == '.' ? '0.' : d;
        _freshInput = false;
      } else {
        if (d == '.' && _display.contains('.')) return;
        _display += d;
      }
    });
  }

  void _pressOp(String op) {
    final val = double.tryParse(_display) ?? 0;
    setState(() {
      if (_accumulator != null && _pendingOp != null && !_freshInput) {
        _accumulator = _eval(_accumulator!, val, _pendingOp!);
        _display = _fmt(_accumulator!);
      } else {
        _accumulator = val;
      }
      _pendingOp = op;
      _history = '${_fmt(_accumulator!)} $op';
      _freshInput = true;
    });
  }

  void _pressEquals() {
    if (_accumulator == null || _pendingOp == null) return;
    final val = double.tryParse(_display) ?? 0;
    setState(() {
      final res = _eval(_accumulator!, val, _pendingOp!);
      _history = '${_fmt(_accumulator!)} $_pendingOp ${_fmt(val)} =';
      _display = res.isNaN || res.isInfinite ? 'Error' : _fmt(res);
      _accumulator = null;
      _pendingOp = null;
      _freshInput = true;
    });
  }

  void _pressUnary(String fn) {
    final val = double.tryParse(_display) ?? 0;
    double res = val;
    switch (fn) {
      case '±':
        res = -val;
        break;
      case '%':
        res = (_accumulator ?? 1) * val / 100.0;
        break;
      case '√':
        res = val < 0 ? double.nan : math.sqrt(val);
        break;
      case 'x²':
        res = val * val;
        break;
      case '1/x':
        res = val == 0 ? double.nan : 1.0 / val;
        break;
      case 'sin':
        res = math.sin(val * math.pi / 180.0);
        break;
      case 'cos':
        res = math.cos(val * math.pi / 180.0);
        break;
      case 'tan':
        res = math.tan(val * math.pi / 180.0);
        break;
      case 'ln':
        res = val <= 0 ? double.nan : math.log(val);
        break;
      case 'log':
        res = val <= 0 ? double.nan : math.log(val) / math.ln10;
        break;
      case 'π':
        res = math.pi;
        break;
    }
    setState(() {
      _display = res.isNaN || res.isInfinite ? 'Error' : _fmt(res);
      _freshInput = true;
    });
  }

  double _eval(double a, double b, String op) {
    switch (op) {
      case '+':
        return a + b;
      case '−':
        return a - b;
      case '×':
        return a * b;
      case '÷':
        return b == 0 ? double.nan : a / b;
      case '^':
        return math.pow(a, b).toDouble();
      default:
        return b;
    }
  }

  String _fmt(double v) {
    if (v == v.roundToDouble() && v.abs() < 1e12) {
      return v.toInt().toString();
    }
    return v.toStringAsPrecision(10).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return Container(
      color: p.background,
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          Row(
            children: [
              TextButton(
                onPressed: () => setState(() => _scientific = !_scientific),
                child: Text(
                  _scientific ? 'standard' : 'scientific',
                  style: TextStyle(fontFamily: 'SegoeUI', color: p.accent, fontSize: 15),
                ),
              ),
              const Spacer(),
              if (_memory != 0)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text('M', style: TextStyle(color: p.accent, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
          // Display
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            alignment: Alignment.centerRight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _history,
                  maxLines: 1,
                  style: TextStyle(fontFamily: 'SegoeUI', fontSize: 15, color: p.foregroundSubtle),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    _display,
                    style: TextStyle(
                      fontFamily: 'SegoeUI',
                      fontSize: 54,
                      fontWeight: FontWeight.w300,
                      color: p.foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          if (_scientific)
            Row(
              children: [
                for (final fn in ['sin', 'cos', 'tan', 'ln', 'log', 'π'])
                  Expanded(
                    child: _CalcKey(
                      label: fn,
                      bg: p.chrome,
                      fg: p.onChrome,
                      height: 44,
                      onTap: () => _pressUnary(fn),
                    ),
                  ),
              ],
            ),
          Expanded(
            child: Column(
              children: [
                _row([
                  _key('MC', p.chrome, p.onChrome, () => setState(() => _memory = 0)),
                  _key('MR', p.chrome, p.onChrome, () => setState(() {
                        _display = _fmt(_memory);
                        _freshInput = true;
                      })),
                  _key('M+', p.chrome, p.onChrome, () => setState(() => _memory += double.tryParse(_display) ?? 0)),
                  _key('C', p.chrome, p.onChrome, () => setState(() {
                        _display = '0';
                        _history = '';
                        _accumulator = null;
                        _pendingOp = null;
                        _freshInput = true;
                      })),
                ]),
                _row([
                  _key('⌫', p.chrome, p.onChrome, () => setState(() {
                        if (_display.length <= 1 || _freshInput) {
                          _display = '0';
                          _freshInput = true;
                        } else {
                          _display = _display.substring(0, _display.length - 1);
                        }
                      })),
                  _key('x²', p.chrome, p.onChrome, () => _pressUnary('x²')),
                  _key('√', p.chrome, p.onChrome, () => _pressUnary('√')),
                  _key('÷', p.chrome, p.onChrome, () => _pressOp('÷')),
                ]),
                _row([
                  _key('7', p.isDark ? const Color(0xFF2B2B2B) : const Color(0xFFEEEEEE), p.foreground, () => _pressDigit('7')),
                  _key('8', p.isDark ? const Color(0xFF2B2B2B) : const Color(0xFFEEEEEE), p.foreground, () => _pressDigit('8')),
                  _key('9', p.isDark ? const Color(0xFF2B2B2B) : const Color(0xFFEEEEEE), p.foreground, () => _pressDigit('9')),
                  _key('×', p.chrome, p.onChrome, () => _pressOp('×')),
                ]),
                _row([
                  _key('4', p.isDark ? const Color(0xFF2B2B2B) : const Color(0xFFEEEEEE), p.foreground, () => _pressDigit('4')),
                  _key('5', p.isDark ? const Color(0xFF2B2B2B) : const Color(0xFFEEEEEE), p.foreground, () => _pressDigit('5')),
                  _key('6', p.isDark ? const Color(0xFF2B2B2B) : const Color(0xFFEEEEEE), p.foreground, () => _pressDigit('6')),
                  _key('−', p.chrome, p.onChrome, () => _pressOp('−')),
                ]),
                _row([
                  _key('1', p.isDark ? const Color(0xFF2B2B2B) : const Color(0xFFEEEEEE), p.foreground, () => _pressDigit('1')),
                  _key('2', p.isDark ? const Color(0xFF2B2B2B) : const Color(0xFFEEEEEE), p.foreground, () => _pressDigit('2')),
                  _key('3', p.isDark ? const Color(0xFF2B2B2B) : const Color(0xFFEEEEEE), p.foreground, () => _pressDigit('3')),
                  _key('+', p.chrome, p.onChrome, () => _pressOp('+')),
                ]),
                _row([
                  _key('±', p.isDark ? const Color(0xFF2B2B2B) : const Color(0xFFEEEEEE), p.foreground, () => _pressUnary('±')),
                  _key('0', p.isDark ? const Color(0xFF2B2B2B) : const Color(0xFFEEEEEE), p.foreground, () => _pressDigit('0')),
                  _key('.', p.isDark ? const Color(0xFF2B2B2B) : const Color(0xFFEEEEEE), p.foreground, () => _pressDigit('.')),
                  _key('=', p.accent, Colors.white, _pressEquals),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(List<Widget> children) => Expanded(child: Row(children: children));

  Widget _key(String label, Color bg, Color fg, VoidCallback onTap) {
    return Expanded(child: _CalcKey(label: label, bg: bg, fg: fg, onTap: onTap));
  }
}

class _CalcKey extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;
  final double? height;
  final VoidCallback onTap;

  const _CalcKey({
    required this.label,
    required this.bg,
    required this.fg,
    this.height,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Material(
        color: bg,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: height ?? double.infinity,
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 22,
                  fontWeight: FontWeight.w400,
                  color: fg,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
