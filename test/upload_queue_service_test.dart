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
  });
}
