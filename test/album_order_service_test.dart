import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/services/album_order_service.dart';
import 'package:gallerie/services/cloud_sync_service.dart';

class _MockPhoto {
  final int id;
  final String filename;
  final String captureDate;

  const _MockPhoto({
    required this.id,
    required this.filename,
    required this.captureDate,
  });

  String get dateFolder => '';
  String get year => '2026';
}

void main() {
  group('AlbumOrderService', () {
    const items = [
      _MockPhoto(id: 1, filename: 'C_plage.jpg', captureDate: '2026-07-02 10:00:00'),
      _MockPhoto(id: 2, filename: 'A_depart.jpg', captureDate: '2026-07-01 08:00:00'),
      _MockPhoto(id: 3, filename: 'B_soir.jpg', captureDate: '2026-07-03 21:00:00'),
    ];

    test('parses AlbumOrderConfig from custom_albums metadata', () {
      final records = [
        CustomAlbumRecord(
          id: '__order__album_42',
          name: jsonEncode({
            'mode': 'custom',
            'order': [3, 1, 2],
          }),
          parentId: AlbumOrderService.kOrderMetaParentId,
          isFolder: false,
        ),
      ];

      final parsed = AlbumOrderService.parseFromCustomAlbums(records);
      expect(parsed['album_42']?.defaultMode, AlbumSortMode.custom);
      expect(parsed['album_42']?.customPhotoIds, [3, 1, 2]);
    });

    test('sorts by captureDateDesc, captureDateAsc, alphabetical, and custom', () {
      List<int> runSort(AlbumSortMode mode, {List<int> custom = const []}) {
        return AlbumOrderService.sortItems<_MockPhoto>(
          items: items,
          mode: mode,
          customOrderIds: custom,
          getId: (p) => p.id,
          getFilename: (p) => p.filename,
          getCaptureDate: (p) => p.captureDate,
          getDateFolder: (p) => p.dateFolder,
          getYear: (p) => p.year,
        ).map((p) => p.id).toList();
      }

      expect(runSort(AlbumSortMode.captureDateDesc), [3, 1, 2]);
      expect(runSort(AlbumSortMode.captureDateAsc), [2, 1, 3]);
      expect(runSort(AlbumSortMode.alphabetical), [2, 3, 1]);
      expect(runSort(AlbumSortMode.custom, custom: [1, 3]), [1, 3, 2]);
    });
  });
}
