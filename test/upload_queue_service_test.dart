import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/services/upload_queue_service.dart';

void main() {
  group('UploadQueueService helpers & persistence', () {
    test('detects video filenames and MIME types accurately', () {
      expect(UploadQueueService.isVideoFilename('IMG_001.JPG'), isFalse);
      expect(UploadQueueService.isVideoFilename('photo.png'), isFalse);
      expect(UploadQueueService.isVideoFilename('VID_2026.MP4'), isTrue);
      expect(UploadQueueService.isVideoFilename('clip.mov'), isTrue);

      expect(UploadQueueService.mimeTypeForFilename('photo.jpg'), 'image/jpeg');
      expect(UploadQueueService.mimeTypeForFilename('image.png'), 'image/png');
      expect(UploadQueueService.mimeTypeForFilename('shot.heic'), 'image/heic');
      expect(UploadQueueService.mimeTypeForFilename('clip.mov'), 'video/quicktime');
      expect(UploadQueueService.mimeTypeForFilename('movie.mp4'), 'video/mp4');
    });

    test('UploadTaskItem round-trip JSON resets uploading state to pending on restart', () {
      final original = UploadTaskItem(
        id: 'task_1',
        filename: 'IMG_200.jpg',
        filePath: '/storage/emulated/0/DCIM/IMG_200.jpg',
        fileSize: 4500000,
        mimeType: 'image/jpeg',
        isVideo: false,
        albumId: 'album_vacances',
        albumName: 'Vacances',
        driveFolderName: 'Medias Familly - Vacances',
        countryName: 'France',
        addedByName: 'Romain',
        addedByEmail: 'romain@example.com',
        status: UploadTaskStatus.uploading,
        attempts: 1,
      );

      final restored = UploadTaskItem.fromJson(original.toJson());
      expect(restored.id, original.id);
      expect(restored.filename, original.filename);
      expect(restored.filePath, original.filePath);
      expect(restored.fileSize, original.fileSize);
      expect(restored.albumId, original.albumId);
      expect(restored.driveFolderName, original.driveFolderName);
      expect(restored.status, UploadTaskStatus.pending);
    });

    test('detectDuplicateFilenames catches existing album duplicates and intra-batch duplicates', () {
      final dups = UploadQueueService.detectDuplicateFilenames(
        incomingFilenames: [
          'IMG_001.JPG',
          'IMG_002.jpg',
          'img_002.JPG', // intra-batch duplicate (case-insensitive)
          'IMG_003.jpg',
          '  img_010.png ',
        ],
        existingNormalizedNames: {'img_001.jpg', 'img_010.png'},
      );
      expect(dups, ['IMG_001.JPG', 'img_002.JPG', '  img_010.png ']);
    });
    test('parses capture date from smartphone filenames', () {
      expect(
        parseCaptureDateFromFilename('IMG_20260714_154203.jpg'),
        DateTime(2026, 7, 14, 15, 42, 3),
      );
      expect(
        parseCaptureDateFromFilename('PXL_20260802_091530123.jpg'),
        DateTime(2026, 8, 2, 9, 15, 30),
      );
      expect(
        parseCaptureDateFromFilename('2026-07-14_18-05-12.mp4'),
        DateTime(2026, 7, 14, 18, 5, 12),
      );
      expect(
        parseCaptureDateFromFilename('vacances_2026-07-15.jpg'),
        DateTime(2026, 7, 15),
      );
      expect(parseCaptureDateFromFilename('DSC01234.JPG'), isNull);
    });

    test('extracts DateTimeOriginal from JPEG EXIF header', () {
      // Minimal valid JPEG SOI + APP1 Exif (Little-Endian) with IFD0 -> ExifIFD -> 0x9003
      final dateStr = '2026:07:14 14:22:09\x00'.codeUnits;
      final tiff = <int>[
        // TIFF header: 'II', 42, IFD0 offset = 8
        0x49, 0x49, 0x2A, 0x00, 0x08, 0x00, 0x00, 0x00,
        // IFD0: 1 entry (ExifIFDPointer 0x8769 -> offset 26)
        0x01, 0x00,
        0x69, 0x87, 0x04, 0x00, 0x01, 0x00, 0x00, 0x00, 0x1A, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00, // next IFD = 0
        // ExifIFD at offset 26: 1 entry (DateTimeOriginal 0x9003, count=20, offset=44)
        0x01, 0x00,
        0x03, 0x90, 0x02, 0x00, 0x14, 0x00, 0x00, 0x00, 0x2C, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00, // next IFD = 0
        // Offset 44: ASCII date string
        ...dateStr,
      ];
      final app1Payload = <int>[0x45, 0x78, 0x69, 0x66, 0x00, 0x00, ...tiff];
      final segLen = app1Payload.length + 2;
      final jpeg = Uint8List.fromList([
        0xFF, 0xD8, // SOI
        0xFF, 0xE1, (segLen >> 8) & 0xFF, segLen & 0xFF,
        ...app1Payload,
        0xFF, 0xD9, // EOI
      ]);

      expect(parseJpegExifDateTime(jpeg), DateTime(2026, 7, 14, 14, 22, 9));
    });
  });
}
