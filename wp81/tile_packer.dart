import '../models/app_info.dart';

class TilePlacement {
  final Tile tile;
  final int col;
  final int row;
  final int cols;
  final int rows;

  const TilePlacement({
    required this.tile,
    required this.col,
    required this.row,
    required this.cols,
    required this.rows,
  });
}

class TileGridMetrics {
  final double margin;
  final double gap;
  final double cell;

  const TileGridMetrics({
    required this.margin,
    required this.gap,
    required this.cell,
  });

  /// Exact WVGA (480x800) derived metrics:
  /// outer margin = 5dp, gap = 2.5% of width, cell = (width - 2*5 - (cols-1)*gap) / cols
  factory TileGridMetrics.compute(double width, int columns) {
    const double margin = 5.0;
    final double gap = width * 0.025;
    final double cell = (width - 2 * margin - (columns - 1) * gap) / columns;
    return TileGridMetrics(
      margin: margin,
      gap: gap,
      cell: cell > 12 ? cell : 12,
    );
  }

  double widthFor(int cols) => cols * cell + (cols - 1) * gap;
  double heightFor(int rows) => rows * cell + (rows - 1) * gap;
  double xFor(int col) => margin + col * (cell + gap);
  double yFor(int row) => row * (cell + gap);
}

/// First-fit bin-packer for WP8.1 Start screen tiles.
class TilePacker {
  static List<TilePlacement> pack(List<Tile> tiles, int columns) {
    final occupied = <List<bool>>[];
    final placements = <TilePlacement>[];

    void ensureRows(int needed) {
      while (occupied.length < needed) {
        occupied.add(List<bool>.filled(columns, false));
      }
    }

    bool fits(int col, int row, int cols, int rows) {
      if (col + cols > columns) return false;
      ensureRows(row + rows);
      for (int r = row; r < row + rows; r++) {
        for (int c = col; c < col + cols; c++) {
          if (occupied[r][c]) return false;
        }
      }
      return true;
    }

    void occupy(int col, int row, int cols, int rows) {
      ensureRows(row + rows);
      for (int r = row; r < row + rows; r++) {
        for (int c = col; c < col + cols; c++) {
          occupied[r][c] = true;
        }
      }
    }

    for (final tile in tiles) {
      final cols = tile.size.cols.clamp(1, columns);
      final rows = tile.size.rows.clamp(1, TileSize.maxRows);

      int placedRow = 0;
      int placedCol = 0;
      bool found = false;

      for (int r = 0; !found; r++) {
        ensureRows(r + rows);
        for (int c = 0; c <= columns - cols; c++) {
          if (fits(c, r, cols, rows)) {
            placedRow = r;
            placedCol = c;
            found = true;
            break;
          }
        }
      }

      occupy(placedCol, placedRow, cols, rows);
      placements.add(TilePlacement(
        tile: tile,
        col: placedCol,
        row: placedRow,
        cols: cols,
        rows: rows,
      ));
    }

    return placements;
  }

  static int totalRows(List<TilePlacement> placements) {
    int maxRow = 0;
    for (final p in placements) {
      if (p.row + p.rows > maxRow) maxRow = p.row + p.rows;
    }
    return maxRow;
  }
}
