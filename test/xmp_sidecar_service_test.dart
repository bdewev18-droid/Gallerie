import 'package:flutter_test/flutter_test.dart';
import 'package:gallerie/services/xmp_sidecar_service.dart';

void main() {
  group('XmpSidecarService', () {
    test('generates standard .xmp sidecar filename', () {
      expect(XmpSidecarService.xmpFilenameFor('IMG_1234.JPG'), 'IMG_1234.xmp');
      expect(XmpSidecarService.xmpFilenameFor('DSC0042.ARW'), 'DSC0042.xmp');
      expect(XmpSidecarService.xmpFilenameFor('no_extension'), 'no_extension.xmp');
    });

    test('builds valid XMP with stars, pick flag, and likes for RapidRAW/Lightroom', () {
      final xml = XmpSidecarService.buildXmpContent(
        rating: 4,
        flagStatus: 'pick',
        likedByNames: ['Romain', 'Marie & Luc'],
      );
      expect(xml, contains('xmp:Rating="4"'));
      expect(xml, contains('xmp:Label="Green"'));
      expect(xml, contains('digiKam:PickLabel="3"'));
      expect(xml, contains('xmpDM:good="true"'));
      expect(xml, contains('gallerie:likesCount="2"'));
      expect(xml, contains('<rdf:li>statut:valide</rdf:li>'));
      expect(xml, contains('<rdf:li>liked</rdf:li>'));
      expect(xml, contains('<rdf:li>likes:2</rdf:li>'));
      expect(xml, contains('<rdf:li>like:Marie &amp; Luc</rdf:li>'));
    });

    test('builds valid XMP for rejected photo with 0 stars', () {
      final xml = XmpSidecarService.buildXmpContent(
        rating: 0,
        flagStatus: 'reject',
      );
      expect(xml, contains('xmp:Rating="0"'));
      expect(xml, contains('xmp:Label="Red"'));
      expect(xml, contains('digiKam:PickLabel="1"'));
      expect(xml, contains('xmpDM:good="false"'));
      expect(xml, contains('<rdf:li>statut:rejete</rdf:li>'));
    });

    test('builds valid XMP for choose (?) status', () {
      final xml = XmpSidecarService.buildXmpContent(
        rating: 3,
        flagStatus: 'choose',
      );
      expect(xml, contains('xmp:Rating="3"'));
      expect(xml, contains('xmp:Label="Yellow"'));
      expect(xml, contains('digiKam:PickLabel="2"'));
      expect(xml, contains('gallerie:flagStatus="choose"'));
      expect(xml, contains('<rdf:li>statut:a_choisir</rdf:li>'));
    });
  });
}
