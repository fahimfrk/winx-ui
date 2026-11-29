import 'dart:math';
import 'package:flutter/material.dart';
import '../../wp81/wp81_palette.dart';

enum _Suit { spades, hearts, clubs, diamonds }

class _Card {
  final _Suit suit;
  final int rank; // 1..13
  bool faceUp;
  _Card(this.suit, this.rank, {this.faceUp = false});

  bool get isRed => suit == _Suit.hearts || suit == _Suit.diamonds;

  String get rankLabel {
    switch (rank) {
      case 1:
        return 'A';
      case 11:
        return 'J';
      case 12:
        return 'Q';
      case 13:
        return 'K';
      default:
        return '$rank';
    }
  }

  String get suitSymbol {
    switch (suit) {
      case _Suit.spades:
        return '♠';
      case _Suit.hearts:
        return '♥';
      case _Suit.clubs:
        return '♣';
      case _Suit.diamonds:
        return '♦';
    }
  }
}

/// Windows Phone Metro Klondike Solitaire.
class MetroSolitaireApp extends StatefulWidget {
  final WP81Palette palette;
  const MetroSolitaireApp({super.key, required this.palette});

  @override
  State<MetroSolitaireApp> createState() => _MetroSolitaireAppState();
}

class _MetroSolitaireAppState extends State<MetroSolitaireApp> {
  final List<_Card> _stock = [];
  final List<_Card> _waste = [];
  final List<List<_Card>> _foundations = List.generate(4, (_) => []);
  final List<List<_Card>> _tableau = List.generate(7, (_) => []);

  int? _selSource; // -1 = waste, 0..6 = tableau
  int _selCardIndex = -1;
  int _moves = 0;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() {
    final deck = <_Card>[];
    for (final s in _Suit.values) {
      for (int r = 1; r <= 13; r++) {
        deck.add(_Card(s, r));
      }
    }
    deck.shuffle(Random());

    _stock.clear();
    _waste.clear();
    for (final f in _foundations) {
      f.clear();
    }
    for (final t in _tableau) {
      t.clear();
    }

    int idx = 0;
    for (int col = 0; col < 7; col++) {
      for (int row = 0; row <= col; row++) {
        final c = deck[idx++];
        c.faceUp = (row == col);
        _tableau[col].add(c);
      }
    }
    _stock.addAll(deck.sublist(idx));
    _selSource = null;
    _selCardIndex = -1;
    _moves = 0;
    setState(() {});
  }

  void _drawStock() {
    setState(() {
      _selSource = null;
      if (_stock.isNotEmpty) {
        final c = _stock.removeLast()..faceUp = true;
        _waste.add(c);
      } else {
        while (_waste.isNotEmpty) {
          _stock.add(_waste.removeLast()..faceUp = false);
        }
      }
      _moves++;
    });
  }

  bool _canPlaceOnFoundation(_Card card, List<_Card> pile) {
    if (pile.isEmpty) return card.rank == 1;
    final top = pile.last;
    return top.suit == card.suit && card.rank == top.rank + 1;
  }

  bool _canPlaceOnTableau(_Card card, List<_Card> col) {
    if (col.isEmpty) return card.rank == 13;
    final top = col.last;
    return top.faceUp && top.isRed != card.isRed && card.rank == top.rank - 1;
  }

  void _tryMoveToFoundation(int fIdx) {
    if (_selSource == null) return;
    _Card? moving;
    if (_selSource == -1 && _waste.isNotEmpty) {
      moving = _waste.last;
    } else if (_selSource != null && _selSource! >= 0) {
      final col = _tableau[_selSource!];
      if (_selCardIndex == col.length - 1) moving = col.last;
    }
    if (moving == null || !_canPlaceOnFoundation(moving, _foundations[fIdx])) return;

    setState(() {
      if (_selSource == -1) {
        _foundations[fIdx].add(_waste.removeLast());
      } else {
        final col = _tableau[_selSource!];
        _foundations[fIdx].add(col.removeLast());
        if (col.isNotEmpty) col.last.faceUp = true;
      }
      _selSource = null;
      _moves++;
    });
  }

  void _tapTableau(int colIdx, int cardIdx) {
    final col = _tableau[colIdx];
    if (_selSource == null) {
      if (col.isEmpty) return;
      if (cardIdx < 0 || !col[cardIdx].faceUp) return;
      setState(() {
        _selSource = colIdx;
        _selCardIndex = cardIdx;
      });
      return;
    }

    if (_selSource == colIdx && _selCardIndex == cardIdx) {
      // Double tap shortcut: try auto-move to foundation
      if (cardIdx == col.length - 1) {
        for (int f = 0; f < 4; f++) {
          if (_canPlaceOnFoundation(col.last, _foundations[f])) {
            _tryMoveToFoundation(f);
            return;
          }
        }
      }
      setState(() => _selSource = null);
      return;
    }

    List<_Card> moving;
    if (_selSource == -1) {
      if (_waste.isEmpty) return;
      moving = [_waste.last];
    } else {
      moving = _tableau[_selSource!].sublist(_selCardIndex);
    }

    if (_canPlaceOnTableau(moving.first, col)) {
      setState(() {
        if (_selSource == -1) {
          col.add(_waste.removeLast());
        } else {
          final src = _tableau[_selSource!];
          col.addAll(src.sublist(_selCardIndex));
          src.removeRange(_selCardIndex, src.length);
          if (src.isNotEmpty) src.last.faceUp = true;
        }
        _selSource = null;
        _moves++;
      });
    } else {
      setState(() => _selSource = null);
    }
  }

  bool get _isWon => _foundations.every((f) => f.length == 13);

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return Container(
      color: p.isDark ? const Color(0xFF0A2E1A) : const Color(0xFF1A5E36),
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                'solitaire',
                style: TextStyle(
                  fontFamily: 'SegoeUI',
                  fontSize: 26,
                  fontWeight: FontWeight.w300,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              Text(
                'moves: $_moves',
                style: const TextStyle(fontFamily: 'SegoeUI', color: Colors.white70),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: _deal,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  color: p.accent,
                  child: const Text('new deal', style: TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
          if (_isWon)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'YOU WON!',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.amber),
              ),
            ),
          const SizedBox(height: 10),
          // Top row: Stock, Waste, spacer, 4 Foundations
          Row(
            children: [
              _cardSlot(
                child: _stock.isEmpty
                    ? const Icon(Icons.refresh, color: Colors.white70)
                    : _cardBack(p),
                onTap: _drawStock,
              ),
              const SizedBox(width: 6),
              _cardSlot(
                selected: _selSource == -1,
                child: _waste.isEmpty ? null : _cardFace(_waste.last),
                onTap: () {
                  if (_waste.isEmpty) return;
                  setState(() {
                    if (_selSource == -1) {
                      for (int f = 0; f < 4; f++) {
                        if (_canPlaceOnFoundation(_waste.last, _foundations[f])) {
                          _tryMoveToFoundation(f);
                          return;
                        }
                      }
                      _selSource = null;
                    } else {
                      _selSource = -1;
                    }
                  });
                },
              ),
              const Spacer(),
              for (int f = 0; f < 4; f++) ...[
                _cardSlot(
                  child: _foundations[f].isEmpty
                      ? const Text('A', style: TextStyle(color: Colors.white38, fontSize: 18))
                      : _cardFace(_foundations[f].last),
                  onTap: () => _tryMoveToFoundation(f),
                ),
                if (f < 3) const SizedBox(width: 4),
              ],
            ],
          ),
          const SizedBox(height: 14),
          // 7 Tableau columns
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(7, (colIdx) {
                final col = _tableau[colIdx];
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: col.isEmpty
                        ? GestureDetector(
                            onTap: () => _tapTableau(colIdx, -1),
                            child: Container(
                              height: 64,
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.white24),
                              ),
                            ),
                          )
                        : Stack(
                            children: [
                              for (int i = 0; i < col.length; i++)
                                Positioned(
                                  top: i * 20.0,
                                  left: 0,
                                  right: 0,
                                  height: 64,
                                  child: GestureDetector(
                                    onTap: () => _tapTableau(colIdx, i),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        border: (_selSource == colIdx && i >= _selCardIndex)
                                            ? Border.all(color: p.accent, width: 2.5)
                                            : Border.all(color: Colors.black26),
                                      ),
                                      child: col[i].faceUp
                                          ? _cardFace(col[i])
                                          : _cardBack(p),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardSlot({Widget? child, VoidCallback? onTap, bool selected = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 62,
        decoration: BoxDecoration(
          border: Border.all(
            color: selected ? widget.palette.accent : Colors.white30,
            width: selected ? 2.5 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: child,
      ),
    );
  }

  Widget _cardBack(WP81Palette p) {
    return Container(
      color: p.accent,
      margin: const EdgeInsets.all(2),
      child: const Center(
        child: Icon(Icons.grid_view, size: 16, color: Colors.white38),
      ),
    );
  }

  Widget _cardFace(_Card c) {
    final color = c.isRed ? const Color(0xFFD00000) : Colors.black;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${c.rankLabel}${c.suitSymbol}',
            style: TextStyle(
              fontFamily: 'SegoeUI',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
              height: 1.0,
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                c.suitSymbol,
                style: TextStyle(fontSize: 20, color: color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
