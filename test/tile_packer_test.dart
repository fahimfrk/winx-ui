import 'package:flutter_test/flutter_test.dart';
import 'package:metro_win10_launcher/models/app_info.dart';
import 'package:metro_win10_launcher/wp81/tile_packer.dart';

void main() {
  test('TilePacker packs 1x1 and 2x2 tiles into 4 columns without overlap', () {
    final tiles = [
      Tile(id: 'a', label: 'A', packageName: 'a', size: TileSize.small, index: 0, kind: TileKind.app),
      Tile(id: 'b', label: 'B', packageName: 'b', size: TileSize.small, index: 1, kind: TileKind.app),
      Tile(id: 'c', label: 'C', packageName: 'c', size: TileSize.medium, index: 2, kind: TileKind.app),
      Tile(id: 'd', label: 'D', packageName: 'd', size: TileSize.small, index: 3, kind: TileKind.app),
      Tile(id: 'e', label: 'E', packageName: 'e', size: TileSize.wide, index: 4, kind: TileKind.app),
    ];

    final placements = TilePacker.pack(tiles, 4);
    expect(placements.length, 5);
    expect(placements[0].col, 0);
    expect(placements[0].row, 0);
    expect(placements[1].col, 1);
    expect(placements[1].row, 0);
    expect(placements[2].col, 2);
    expect(placements[2].row, 0);
    // 'd' (1x1) slides up into row 1 col 0
    expect(placements[3].col, 0);
    expect(placements[3].row, 1);
    // 'e' (4x2) starts at row 2 col 0
    expect(placements[4].col, 0);
    expect(placements[4].row, 2);
  });
}
