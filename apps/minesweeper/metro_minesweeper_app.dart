import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../wp81/wp81_palette.dart';

enum MinesweeperDifficulty { easy, medium, hard }

/// Windows Phone Metro Minesweeper.
class MetroMinesweeperApp extends StatefulWidget {
  final WP81Palette palette;
  const MetroMinesweeperApp({super.key, required this.palette});

  @override
  State<MetroMinesweeperApp> createState() => _MetroMinesweeperAppState();
}

class _MetroMinesweeperAppState extends State<MetroMinesweeperApp> {
  MinesweeperDifficulty _diff = MinesweeperDifficulty.easy;
  late int _rows;
  late int _cols;
  late int _mineCount;
  late List<bool> _mines;
  late List<bool> _revealed;
  late List<bool> _flagged;
  late List<int> _adjacent;
  bool _generated = false;
  bool _gameOver = false;
  bool _won = false;
  bool _flagMode = false;
  int _elapsed = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _newGame();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _newGame() {
    _timer?.cancel();
    switch (_diff) {
      case MinesweeperDifficulty.easy:
        _rows = 9;
        _cols = 9;
        _mineCount = 10;
        break;
      case MinesweeperDifficulty.medium:
        _rows = 14;
        _cols = 10;
        _mineCount = 24;
        break;
      case MinesweeperDifficulty.hard:
        _rows = 18;
        _cols = 12;
        _mineCount = 42;
        break;
    }
    final n = _rows * _cols;
    _mines = List.filled(n, false);
    _revealed = List.filled(n, false);
    _flagged = List.filled(n, false);
    _adjacent = List.filled(n, 0);
    _generated = false;
    _gameOver = false;
    _won = false;
    _elapsed = 0;
    setState(() {});
  }

  void _placeMines(int safeIdx) {
    final rng = Random();
    int placed = 0;
    while (placed < _mineCount) {
      final idx = rng.nextInt(_rows * _cols);
      if (idx == safeIdx || _mines[idx]) continue;
      _mines[idx] = true;
      placed++;
    }
    for (int r = 0; r < _rows; r++) {
      for (int c = 0; c < _cols; c++) {
        int cnt = 0;
        for (int dr = -1; dr <= 1; dr++) {
          for (int dc = -1; dc <= 1; dc++) {
            final nr = r + dr;
            final nc = c + dc;
            if (nr >= 0 && nr < _rows && nc >= 0 && nc < _cols) {
              if (_mines[nr * _cols + nc]) cnt++;
            }
          }
        }
        _adjacent[r * _cols + c] = cnt;
      }
    }
    _generated = true;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_gameOver && !_won) {
        setState(() => _elapsed++);
      }
    });
  }

  void _tapCell(int idx) {
    if (_gameOver || _won) return;
    if (_flagMode) {
      _toggleFlag(idx);
      return;
    }
    if (_flagged[idx]) return;
    if (!_generated) _placeMines(idx);

    if (_revealed[idx]) {
      _chord(idx);
      return;
    }

    setState(() {
      if (_mines[idx]) {
        _gameOver = true;
        _timer?.cancel();
        for (int i = 0; i < _mines.length; i++) {
          if (_mines[i]) _revealed[i] = true;
        }
      } else {
        _floodReveal(idx);
        _checkWin();
      }
    });
  }

  void _toggleFlag(int idx) {
    if (_gameOver || _won || _revealed[idx]) return;
    setState(() => _flagged[idx] = !_flagged[idx]);
  }

  void _floodReveal(int idx) {
    final queue = <int>[idx];
    while (queue.isNotEmpty) {
      final cur = queue.removeLast();
      if (_revealed[cur] || _flagged[cur]) continue;
      _revealed[cur] = true;
      if (_adjacent[cur] == 0) {
        final r = cur ~/ _cols;
        final c = cur % _cols;
        for (int dr = -1; dr <= 1; dr++) {
          for (int dc = -1; dc <= 1; dc++) {
            final nr = r + dr;
            final nc = c + dc;
            if (nr >= 0 && nr < _rows && nc >= 0 && nc < _cols) {
              final nIdx = nr * _cols + nc;
              if (!_revealed[nIdx] && !_mines[nIdx]) queue.add(nIdx);
            }
          }
        }
      }
    }
  }

  void _chord(int idx) {
    final adj = _adjacent[idx];
    if (adj == 0) return;
    final r = idx ~/ _cols;
    final c = idx % _cols;
    int flags = 0;
    final neighbors = <int>[];
    for (int dr = -1; dr <= 1; dr++) {
      for (int dc = -1; dc <= 1; dc++) {
        final nr = r + dr;
        final nc = c + dc;
        if (nr >= 0 && nr < _rows && nc >= 0 && nc < _cols) {
          final nIdx = nr * _cols + nc;
          neighbors.add(nIdx);
          if (_flagged[nIdx]) flags++;
        }
      }
    }
    if (flags == adj) {
      setState(() {
        for (final n in neighbors) {
          if (!_flagged[n] && !_revealed[n]) {
            if (_mines[n]) {
              _gameOver = true;
              _timer?.cancel();
            } else {
              _floodReveal(n);
            }
          }
        }
        _checkWin();
      });
    }
  }

  void _checkWin() {
    int unrevealed = 0;
    for (int i = 0; i < _revealed.length; i++) {
      if (!_revealed[i]) unrevealed++;
    }
    if (unrevealed == _mineCount) {
      _won = true;
      _timer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final flagsPlaced = _flagged.where((f) => f).length;
    final remaining = _mineCount - flagsPlaced;

    return Container(
      color: p.background,
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'minesweeper',
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 28,
                  fontWeight: FontWeight.w300,
                  color: p.foreground,
                ),
              ),
              const Spacer(),
              DropdownButton<MinesweeperDifficulty>(
                value: _diff,
                dropdownColor: p.chrome,
                style: TextStyle(color: p.foreground, fontFamily: 'SegoeUI'),
                underline: const SizedBox(),
                items: const [
                  DropdownMenuItem(value: MinesweeperDifficulty.easy, child: Text('Easy')),
                  DropdownMenuItem(value: MinesweeperDifficulty.medium, child: Text('Medium')),
                  DropdownMenuItem(value: MinesweeperDifficulty.hard, child: Text('Hard')),
                ],
                onChanged: (d) {
                  if (d != null) {
                    _diff = d;
                    _newGame();
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                color: p.chrome,
                child: Text(
                  '💣 $remaining',
                  style: TextStyle(color: p.onChrome, fontFamily: 'SegoeUI', fontSize: 16),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                color: p.chrome,
                child: Text(
                  '⏱ ${_elapsed}s',
                  style: TextStyle(color: p.onChrome, fontFamily: 'SegoeUI', fontSize: 16),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => setState(() => _flagMode = !_flagMode),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  color: _flagMode ? p.accent : p.chrome,
                  child: Text(
                    _flagMode ? '⚑ flag' : '⛏ dig',
                    style: TextStyle(
                      color: _flagMode ? Colors.white : p.onChrome,
                      fontFamily: 'SegoeUI',
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _newGame,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  color: p.accent,
                  child: const Text(
                    'new',
                    style: TextStyle(color: Colors.white, fontFamily: 'SegoeUI', fontSize: 15),
                  ),
                ),
              ),
            ],
          ),
          if (_gameOver || _won)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _won ? 'YOU WIN! (${_elapsed}s)' : 'BOOM! GAME OVER',
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: _won ? const Color(0xFF60A917) : const Color(0xFFE51400),
                ),
              ),
            ),
          const SizedBox(height: 10),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: _cols / _rows,
                child: GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: _cols,
                    mainAxisSpacing: 2,
                    crossAxisSpacing: 2,
                  ),
                  itemCount: _rows * _cols,
                  itemBuilder: (context, idx) {
                    final rev = _revealed[idx];
                    final flg = _flagged[idx];
                    final mine = _mines[idx];
                    final adj = _adjacent[idx];

                    Color bg = rev
                        ? (mine ? const Color(0xFFE51400) : p.chrome)
                        : p.accent;
                    String text = '';
                    Color textColor = p.foreground;
                    if (rev) {
                      if (mine) {
                        text = '💣';
                      } else if (adj > 0) {
                        text = '$adj';
                        textColor = _numColor(adj, p);
                      }
                    } else if (flg) {
                      text = '⚑';
                      textColor = Colors.white;
                    }

                    return GestureDetector(
                      onTap: () => _tapCell(idx),
                      onLongPress: () => _toggleFlag(idx),
                      child: Container(
                        color: bg,
                        alignment: Alignment.center,
                        child: Text(
                          text,
                          style: TextStyle(
                            fontFamily: 'SegoeUI',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _numColor(int n, WP81Palette p) {
    switch (n) {
      case 1:
        return const Color(0xFF1BA1E2);
      case 2:
        return const Color(0xFF60A917);
      case 3:
        return const Color(0xFFE51400);
      case 4:
        return const Color(0xFFAA00FF);
      default:
        return p.onChrome;
    }
  }
}
