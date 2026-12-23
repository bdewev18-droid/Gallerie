import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/cloud_sync_service.dart';

enum WonderCategory { modern, ancient, nature }

class WorldWonder {
  final String id;
  final String name;
  final WonderCategory category;
  final String countryIso;
  final String countryName;
  final String flag;
  final String locationName;
  final double lat;
  final double lon;
  final String era;
  final String status;
  final String description;
  final String imageUrl;
  final List<String> keywords;

  const WorldWonder({
    required this.id,
    required this.name,
    required this.category,
    required this.countryIso,
    required this.countryName,
    required this.flag,
    required this.locationName,
    required this.lat,
    required this.lon,
    required this.era,
    required this.status,
    required this.description,
    required this.imageUrl,
    required this.keywords,
  });

  String get assetImagePath => 'assets/images/wonders/$id.jpg';
}

class WonderCoverImage extends StatelessWidget {
  final WorldWonder wonder;
  final String? userPhotoUrl;
  final BoxFit fit;
  final double fallbackFlagSize;

  const WonderCoverImage({
    super.key,
    required this.wonder,
    this.userPhotoUrl,
    this.fit = BoxFit.cover,
    this.fallbackFlagSize = 24,
  });

  Widget _buildFallback() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0E7490), Color(0xFFF97316)],
        ),
      ),
      child: Center(
        child: Text(wonder.flag, style: TextStyle(fontSize: fallbackFlagSize)),
      ),
    );
  }

  Widget _buildBundledAsset() {
    return Image.asset(
      wonder.assetImagePath,
      fit: fit,
      errorBuilder: (_, __, ___) => _buildFallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = userPhotoUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return Image.network(
        url,
        fit: fit,
        errorBuilder: (_, __, ___) => _buildBundledAsset(),
      );
    }
    return _buildBundledAsset();
  }
}

class WonderAlbumOption {
  final String id;
  final String name;
  final int count;

  const WonderAlbumOption({
    required this.id,
    required this.name,
    required this.count,
  });
}

class WonderPhotoPreview {
  final int id;
  final String filename;
  final String? thumbnailUrl;
  final String? largePreviewUrl;
  final String captureDate;

  const WonderPhotoPreview({
    required this.id,
    required this.filename,
    this.thumbnailUrl,
    this.largePreviewUrl,
    this.captureDate = '',
  });
}

class WonderUserState {
  final bool manualVisited;
  final String? assignedAlbumId;
  final bool albumUnlinked;
  final List<int> assignedPhotoIds;
  final int? coverPhotoId;
  final bool useDefaultCover;

  const WonderUserState({
    this.manualVisited = false,
    this.assignedAlbumId,
    this.albumUnlinked = false,
    this.assignedPhotoIds = const [],
    this.coverPhotoId,
    this.useDefaultCover = false,
  });

  WonderUserState copyWith({
    bool? manualVisited,
    String? assignedAlbumId,
    bool clearAssignedAlbumId = false,
    bool? albumUnlinked,
    List<int>? assignedPhotoIds,
    int? coverPhotoId,
    bool clearCoverPhotoId = false,
    bool? useDefaultCover,
  }) {
    return WonderUserState(
      manualVisited: manualVisited ?? this.manualVisited,
      assignedAlbumId: clearAssignedAlbumId ? null : (assignedAlbumId ?? this.assignedAlbumId),
      albumUnlinked: albumUnlinked ?? this.albumUnlinked,
      assignedPhotoIds: assignedPhotoIds ?? this.assignedPhotoIds,
      coverPhotoId: clearCoverPhotoId ? null : (coverPhotoId ?? this.coverPhotoId),
      useDefaultCover: useDefaultCover ?? this.useDefaultCover,
    );
  }

  Map<String, dynamic> toJson() => {
        'manualVisited': manualVisited,
        if (assignedAlbumId != null) 'assignedAlbumId': assignedAlbumId,
        if (albumUnlinked) 'albumUnlinked': true,
        if (assignedPhotoIds.isNotEmpty) 'assignedPhotoIds': assignedPhotoIds,
        if (coverPhotoId != null) 'coverPhotoId': coverPhotoId,
        if (useDefaultCover) 'useDefaultCover': true,
      };

  factory WonderUserState.fromJson(Map<String, dynamic> json) {
    final rawIds = json['assignedPhotoIds'];
    final parsedIds = rawIds is List
        ? rawIds.map((e) => e is int ? e : int.tryParse('$e')).whereType<int>().toList()
        : const <int>[];
    final rawCover = json['coverPhotoId'];
    final parsedCover = rawCover is int ? rawCover : (rawCover != null ? int.tryParse('$rawCover') : null);
    return WonderUserState(
      manualVisited: json['manualVisited'] as bool? ?? false,
      assignedAlbumId: json['assignedAlbumId'] as String?,
      albumUnlinked: json['albumUnlinked'] as bool? ?? false,
      assignedPhotoIds: parsedIds,
      coverPhotoId: parsedCover,
      useDefaultCover: json['useDefaultCover'] as bool? ?? false,
    );
  }
}

class WonderEvaluation {
  final WorldWonder wonder;
  final bool isVisited;
  final String? validationSource; // 'GPS', 'Album', 'Photos', 'Manuel'
  final String? linkedAlbumId;
  final String? linkedAlbumName;
  final List<int> assignedPhotoIds;
  final List<WonderPhotoPreview> photos;
  final int? coverPhotoId;
  final bool useDefaultCover;

  const WonderEvaluation({
    required this.wonder,
    required this.isVisited,
    this.validationSource,
    this.linkedAlbumId,
    this.linkedAlbumName,
    this.assignedPhotoIds = const [],
    this.photos = const [],
    this.coverPhotoId,
    this.useDefaultCover = false,
  });

  WonderPhotoPreview? get resolvedCoverPhoto {
    if (useDefaultCover || photos.isEmpty) return null;
    if (coverPhotoId != null) {
      for (final p in photos) {
        if (p.id == coverPhotoId) return p;
      }
    }
    return photos.first;
  }

  bool get isDefaultCoverActive => resolvedCoverPhoto == null;

  String? get resolvedCoverUrl {
    final p = resolvedCoverPhoto;
    if (p == null) return null;
    return p.largePreviewUrl ?? p.thumbnailUrl;
  }

  String? get resolvedCoverThumbUrl {
    final p = resolvedCoverPhoto;
    if (p == null) return null;
    return p.thumbnailUrl ?? p.largePreviewUrl;
  }
}

const List<WorldWonder> kWorldWonders = [
  // --- 7 NOUVELLES MERVEILLES DU MONDE ---
  WorldWonder(
    id: 'great_wall',
    name: 'Grande Muraille de Chine',
    category: WonderCategory.modern,
    countryIso: 'CHN',
    countryName: 'Chine',
    flag: '🇨🇳',
    locationName: 'Pékin / Mutianyu, Chine',
    lat: 40.4319,
    lon: 116.5704,
    era: 'VIIe s. av. J.-C. – XVIIe s.',
    status: 'Intact (sections restaurées)',
    description:
        'Ensemble de fortifications militaires s\'étendant sur plus de 21 000 km à travers le nord de la Chine. Érigée sous plusieurs dynasties impériales pour protéger l\'Empire du Milieu, elle serpente sur les crêtes montagneuses avec ses tours de guet emblématiques.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/The_Great_Wall_of_China_at_Jinshanling-edit.jpg?width=800',
    keywords: ['muraille', 'great wall', 'pékin', 'pekin', 'beijing', 'mutianyu', 'badaling'],
  ),
  WorldWonder(
    id: 'petra',
    name: 'Pétra',
    category: WonderCategory.modern,
    countryIso: 'JOR',
    countryName: 'Jordanie',
    flag: '🇯🇴',
    locationName: 'Ma\'an, Jordanie',
    lat: 30.3285,
    lon: 35.4444,
    era: 'IVe s. av. J.-C.',
    status: 'Site archéologique intact',
    description:
        'Ancienne cité nabatéenne sculptée à même les falaises de grès rose au cœur du désert jordanien. Accessible par l\'étroit canyon du Siq, elle révèle le célèbre Khazneh (le Trésor), chef-d\'œuvre de l\'architecture rupestre antique.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Al_Khazneh_Petra_edit_2.jpg?width=800',
    keywords: ['petra', 'pétra', 'jordanie', 'jordan', 'khazneh', 'wadi rum'],
  ),
  WorldWonder(
    id: 'christ_redeemer',
    name: 'Christ Rédempteur',
    category: WonderCategory.modern,
    countryIso: 'BRA',
    countryName: 'Brésil',
    flag: '🇧🇷',
    locationName: 'Rio de Janeiro, Brésil',
    lat: -22.9519,
    lon: -43.2105,
    era: '1931',
    status: 'Intact',
    description:
        'Statue Art déco monumentale de 38 mètres de haut (socle compris) perchée au sommet du mont Corcovado à 710 m d\'altitude. Symbole de Rio de Janeiro et du Brésil, elle offre un panorama spectaculaire sur la baie de Guanabara et le Pain de Sucre.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Christ_the_Redeemer_-_Cristo_Redentor.jpg?width=800',
    keywords: ['corcovado', 'christ rédempteur', 'christ redempteur', 'rio', 'cristo redentor'],
  ),
  WorldWonder(
    id: 'machu_picchu',
    name: 'Machu Picchu',
    category: WonderCategory.modern,
    countryIso: 'PER',
    countryName: 'Pérou',
    flag: '🇵🇪',
    locationName: 'Région de Cuzco, Pérou',
    lat: -13.1631,
    lon: -72.5450,
    era: 'XVe siècle (~1450)',
    status: 'Site archéologique intact',
    description:
        'Citadelle inca perchée à 2 430 m d\'altitude sur un éperon rocheux des Andes péruviennes. Bâtie sous le règne de l\'empereur Pachacutec sans mortier grâce à un ajustement millimétré des pierres, elle est entourée de terrasses agricoles vertigineuses.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Machu_Picchu,_Peru.jpg?width=800',
    keywords: ['machu picchu', 'cuzco', 'cusco', 'pérou', 'perou', 'peru', 'inca'],
  ),
  WorldWonder(
    id: 'chichen_itza',
    name: 'Chichén Itzá',
    category: WonderCategory.modern,
    countryIso: 'MEX',
    countryName: 'Mexique',
    flag: '🇲🇽',
    locationName: 'Yucatán, Mexique',
    lat: 20.6843,
    lon: -88.5678,
    era: 'Ve – XIIIe siècle',
    status: 'Site archéologique intact',
    description:
        'Grande cité maya du Yucatán dominée par la pyramide à degrés d\'El Castillo (temple de Kukulcán). À chaque équinoxe, l\'ombre portée dessine un serpent ondulant le long des marches de l\'escalier nord.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Chichen_Itza_3.jpg?width=800',
    keywords: ['chichen', 'chichén', 'itza', 'yucatan', 'yucatán', 'kukulcan', 'mexique'],
  ),
  WorldWonder(
    id: 'colosseum',
    name: 'Colisée de Rome',
    category: WonderCategory.modern,
    countryIso: 'ITA',
    countryName: 'Italie',
    flag: '🇮🇹',
    locationName: 'Rome, Italie',
    lat: 41.8902,
    lon: 12.4922,
    era: '70 – 80 ap. J.-C.',
    status: 'Intact (monument)',
    description:
        'Plus grand amphithéâtre jamais construit sous l\'Empire romain, capable d\'accueillir plus de 50 000 spectateurs pour les combats de gladiateurs et les spectacles publics. Chef-d\'œuvre d\'ingénierie romaine avec ses voûtes en travertin et son hypogée souterrain.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Colosseo_2020.jpg?width=800',
    keywords: ['colisée', 'colisee', 'colosseum', 'colosseo', 'rome', 'roma'],
  ),
  WorldWonder(
    id: 'taj_mahal',
    name: 'Taj Mahal',
    category: WonderCategory.modern,
    countryIso: 'IND',
    countryName: 'Inde',
    flag: '🇮🇳',
    locationName: 'Agra, Inde',
    lat: 27.1751,
    lon: 78.0421,
    era: '1631 – 1648',
    status: 'Intact',
    description:
        'Mausolée de marbre blanc incrusté de pierres semi-précieuses, commandé par l\'empereur moghol Shâh Jahân en mémoire de son épouse Mumtaz Mahal. Joyau de l\'architecture moghole, il change subtilement de teinte selon la lumière du jour.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Taj_Mahal_(Edited).jpeg?width=800',
    keywords: ['taj mahal', 'agra', 'inde', 'india'],
  ),

  // --- 7 MERVEILLES DU MONDE ANTIQUE ---
  WorldWonder(
    id: 'great_pyramid',
    name: 'Grande Pyramide de Gizeh',
    category: WonderCategory.ancient,
    countryIso: 'EGY',
    countryName: 'Égypte',
    flag: '🇪🇬',
    locationName: 'Gizeh (Le Caire), Égypte',
    lat: 29.9792,
    lon: 31.1342,
    era: '~2560 av. J.-C.',
    status: 'Intact (seule merveille antique encore debout)',
    description:
        'Tombeau du pharaon Khéops et la plus ancienne des sept merveilles du monde antique — mais aussi la seule encore debout. Composée de plus de 2,3 millions de blocs de calcaire, elle fut pendant près de 3 800 ans la plus haute structure construite par l\'homme.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Kheops-Pyramid.jpg?width=800',
    keywords: ['pyramide', 'gizeh', 'giza', 'khéops', 'kheops', 'caire', 'egypte', 'égypte'],
  ),
  WorldWonder(
    id: 'hanging_gardens',
    name: 'Jardins suspendus de Babylone',
    category: WonderCategory.ancient,
    countryIso: 'IRQ',
    countryName: 'Irak',
    flag: '🇮🇶',
    locationName: 'Babylone (près de Hilla), Irak',
    lat: 32.5364,
    lon: 44.4208,
    era: '~600 av. J.-C.',
    status: 'Disparue',
    description:
        'Légendaires terrasses végétales irriguées attribuées au roi Nabuchodonosor II pour rappeler à son épouse les montagnes verdoyantes de sa patrie. Aucune trace archéologique définitive n\'a été retrouvée, ce qui alimente encore le mystère autour de leur emplacement exact.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Hanging_Gardens_of_Babylon.jpg?width=800',
    keywords: ['babylone', 'babylon', 'jardins suspendus'],
  ),
  WorldWonder(
    id: 'temple_artemis',
    name: 'Temple d\'Artémis à Éphèse',
    category: WonderCategory.ancient,
    countryIso: 'TUR',
    countryName: 'Turquie',
    flag: '🇹🇷',
    locationName: 'Selçuk (Éphèse), Turquie',
    lat: 37.9497,
    lon: 27.3639,
    era: '~550 av. J.-C.',
    status: 'Vestiges (colonne restante)',
    description:
        'Sanctuaire monumental de marbre dédié à la déesse Artémis, admiré dans toute la Méditerranée pour ses 127 colonnes ioniques hautes de près de 18 mètres. Incendié puis reconstruit, il ne subsiste aujourd\'hui qu\'une colonne restaurée sur le site d\'Éphèse.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Temple_of_Artemis_at_Ephesus_by_Ferdinand_Knab_(1886)_-_cropped.jpg?width=800',
    keywords: ['éphèse', 'ephese', 'ephesus', 'artémis', 'artemis', 'selcuk'],
  ),
  WorldWonder(
    id: 'statue_zeus',
    name: 'Statue de Zeus à Olympie',
    category: WonderCategory.ancient,
    countryIso: 'GRC',
    countryName: 'Grèce',
    flag: '🇬🇷',
    locationName: 'Olympie, Grèce',
    lat: 37.6380,
    lon: 21.6300,
    era: '~435 av. J.-C.',
    status: 'Disparue (site d\'Olympie visitable)',
    description:
        'Sculpture chryséléphantine (or et ivoire) haute d\'environ 12 mètres, réalisée par Phidias pour le temple de Zeus à Olympie. Le dieu assis sur un trône de cèdre incrusté d\'ébène et de pierres précieuses dominait le sanctuaire des Jeux olympiques antiques.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Le_Jupiter_Olympien_ou_l%27art_de_la_sculpture_antique.jpg?width=800',
    keywords: ['olympie', 'olympia', 'zeus'],
  ),
  WorldWonder(
    id: 'mausoleum_halicarnassus',
    name: 'Mausolée d\'Halicarnasse',
    category: WonderCategory.ancient,
    countryIso: 'TUR',
    countryName: 'Turquie',
    flag: '🇹🇷',
    locationName: 'Bodrum (Halicarnasse), Turquie',
    lat: 37.0379,
    lon: 27.4241,
    era: '~350 av. J.-C.',
    status: 'Vestiges (fondations à Bodrum)',
    description:
        'Tombeau monumental haut de 45 mètres érigé pour le satrape Mausole et son épouse Artémise II. D\'une telle magnificence que le mot « mausolée » vient de son nom, il fut détruit par des tremblements de terre au Moyen Âge.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Mausoleum_at_Halicarnassus_by_Ferdinand_Knab_(1886)_cropped.png?width=800',
    keywords: ['halicarnasse', 'mausolée', 'mausolee', 'bodrum'],
  ),
  WorldWonder(
    id: 'colossus_rhodes',
    name: 'Colosse de Rhodes',
    category: WonderCategory.ancient,
    countryIso: 'GRC',
    countryName: 'Grèce',
    flag: '🇬🇷',
    locationName: 'Île de Rhodes, Grèce',
    lat: 36.4510,
    lon: 28.2278,
    era: '~280 av. J.-C.',
    status: 'Disparue (port de Rhodes visitable)',
    description:
        'Immense statue de bronze d\'environ 32 mètres représentant Hélios, le dieu du Soleil, érigée à l\'entrée du port de Rhodes pour célébrer la victoire sur Démétrios Poliorcète. Elle s\'effondra lors d\'un séisme en 226 av. J.-C.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Colossus_of_Rhodes_by_Ferdinand_Knab_(1886)_cropped.png?width=800',
    keywords: ['rhodes', 'colosse', 'colossus'],
  ),
  WorldWonder(
    id: 'lighthouse_alexandria',
    name: 'Phare d\'Alexandrie',
    category: WonderCategory.ancient,
    countryIso: 'EGY',
    countryName: 'Égypte',
    flag: '🇪🇬',
    locationName: 'Alexandrie, Égypte',
    lat: 31.2139,
    lon: 29.8856,
    era: '~280 av. J.-C.',
    status: 'Disparue (Fort Qaitbay sur le site)',
    description:
        'Tour de marbre blanc haute de plus de 100 mètres sur l\'île de Pharos, guidant les navires jusqu\'au port d\'Alexandrie grâce à un miroir de bronze poli et un feu nocturne. Détruit par des séismes au XIVe siècle, ses blocs reposent sous la mer face au fort Qaitbay.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Pharos_of_Alexandria_by_Ferdinand_Knab_(1886)_cropped.png?width=800',
    keywords: ['alexandrie', 'alexandria', 'phare', 'pharos', 'qaitbay'],
  ),

  // --- 7 NOUVELLES MERVEILLES DE LA NATURE (2011) ---
  WorldWonder(
    id: 'amazon_rainforest',
    name: 'L\'Amazonie',
    category: WonderCategory.nature,
    countryIso: 'BRA',
    countryName: 'Brésil & Amérique du Sud',
    flag: '🇧🇷',
    locationName: 'Bassin amazonien (9 pays), Amérique du Sud',
    lat: -3.4653,
    lon: -62.2159,
    era: 'Élue en 2011 (New7Wonders)',
    status: 'Forêt tropicale & fleuve Amazone',
    description:
        'Plus vaste forêt tropicale humide de la planète (environ 5,5 millions de km²) traversée par l\'Amazone, le fleuve au plus grand débit du monde. Réservoir exceptionnel de biodiversité, elle abrite environ 10 % des espèces connues sur Terre et joue un rôle majeur dans la régulation climatique mondiale.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Amazon17_%285641020319%29.jpg?width=800',
    keywords: ['amazonie', 'amazon', 'amazone', 'manaus'],
  ),
  WorldWonder(
    id: 'halong_bay',
    name: 'Baie d\'Ha Long',
    category: WonderCategory.nature,
    countryIso: 'VNM',
    countryName: 'Viêt Nam',
    flag: '🇻🇳',
    locationName: 'Province de Quảng Ninh, Viêt Nam',
    lat: 20.9101,
    lon: 107.1839,
    era: 'Élue en 2011 (New7Wonders)',
    status: 'Patrimoine mondial UNESCO',
    description:
        'Baie spectaculaire du golfe du Tonkin parsemée de près de 1 600 îles et îlots karstiques calcaires surgissant d\'eaux émeraude. Sculptée par des millions d\'années d\'érosion, elle offre des grottes monumentales, des lagons cachés et des villages flottants emblématiques du Viêt Nam.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Halong_ensemble_%28colour_corrected%29.jpg?width=800',
    keywords: ['ha long', 'halong', 'along', 'vietnam', 'viêt nam'],
  ),
  WorldWonder(
    id: 'iguazu_falls',
    name: 'Chutes d\'Iguazú',
    category: WonderCategory.nature,
    countryIso: 'ARG',
    countryName: 'Argentine / Brésil',
    flag: '🇦🇷',
    locationName: 'Misiones (Argentine) & Paraná (Brésil)',
    lat: -25.6953,
    lon: -54.4367,
    era: 'Élue en 2011 (New7Wonders)',
    status: 'Patrimoine mondial UNESCO',
    description:
        'Ensemble grandiose de 275 cascades s\'étendant sur près de 2,7 km au cœur de la forêt subtropicale, à la frontière entre l\'Argentine et le Brésil. Dominées par l\'impressionnante Garganta del Diablo (Gorge du Diable) haute de plus de 80 mètres, elles forment le plus vaste système de chutes d\'eau au monde.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Iguacu-004.jpg?width=800',
    keywords: ['iguazu', 'iguazú', 'iguaçu', 'iguacu', 'foz do iguaçu'],
  ),
  WorldWonder(
    id: 'jeju_island',
    name: 'Île de Jeju',
    category: WonderCategory.nature,
    countryIso: 'KOR',
    countryName: 'Corée du Sud',
    flag: '🇰🇷',
    locationName: 'Province de Jeju, Corée du Sud',
    lat: 33.4996,
    lon: 126.5312,
    era: 'Élue en 2011 (New7Wonders)',
    status: 'Patrimoine mondial UNESCO',
    description:
        'Île volcanique subtropicale dominée par le mont Hallasan (1 947 m), point culminant de la Corée du Sud. Célèbre pour ses tunnels de lave géants, son cratère côtier de Seongsan Ilchulbong, ses chutes d\'eau plongeant dans l\'océan et ses statues de basalte (Dol Hareubang).',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Jeju_Island.jpg?width=800',
    keywords: ['jeju', 'jeju-do', 'hallasan'],
  ),
  WorldWonder(
    id: 'komodo_island',
    name: 'Île de Komodo',
    category: WonderCategory.nature,
    countryIso: 'IDN',
    countryName: 'Indonésie',
    flag: '🇮🇩',
    locationName: 'Parc national de Komodo, Indonésie',
    lat: -8.5500,
    lon: 119.4833,
    era: 'Élue en 2011 (New7Wonders)',
    status: 'Patrimoine mondial UNESCO',
    description:
        'Île volcanique aride de l\'archipel des Petites îles de la Sonde, célèbre pour être l\'habitat naturel du dragon de Komodo, le plus grand lézard vivant sur Terre. Entourée de récifs coralliens d\'une richesse exceptionnelle et de plages de sable rose, elle forme un sanctuaire terrestre et marin unique.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Komodo_dragon_walking.JPG?width=800',
    keywords: ['komodo', 'flores'],
  ),
  WorldWonder(
    id: 'puerto_princesa',
    name: 'Rivière souterraine de Puerto Princesa',
    category: WonderCategory.nature,
    countryIso: 'PHL',
    countryName: 'Philippines',
    flag: '🇵🇭',
    locationName: 'Île de Palawan, Philippines',
    lat: 10.1926,
    lon: 118.9266,
    era: 'Élue en 2011 (New7Wonders)',
    status: 'Patrimoine mondial UNESCO',
    description:
        'Rivière navigable longue de 8,2 km serpentant sous une spectaculaire chaîne karstique de calcaire avant de se jeter directement dans la mer de Chine méridionale. Ses grottes cathédrales abritent d\'immenses stalactites et stalagmites ainsi qu\'un écosystème souterrain préservé.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/Sabang_daylighthole.jpg?width=800',
    keywords: ['puerto princesa', 'palawan', 'sabang'],
  ),
  WorldWonder(
    id: 'table_mountain',
    name: 'Montagne de la Table',
    category: WonderCategory.nature,
    countryIso: 'ZAF',
    countryName: 'Afrique du Sud',
    flag: '🇿🇦',
    locationName: 'Le Cap, Afrique du Sud',
    lat: -33.9628,
    lon: 18.4098,
    era: 'Élue en 2011 (New7Wonders)',
    status: 'Parc national protégé',
    description:
        'Massif emblématique culminant à 1 085 m et surplombant la ville du Cap par un plateau sommital remarquablement plat long de 3 km, souvent drapé d\'une nappe nuageuse appelée la « nappe ». Il abrite une flore unique au monde (le fynbos du royaume floral du Cap) avec plus de 1 400 espèces végétales.',
    imageUrl: 'https://commons.wikimedia.org/wiki/Special:FilePath/View_from_Signal_Hill.jpg?width=800',
    keywords: ['montagne de la table', 'table mountain', 'le cap', 'cape town'],
  ),
];

class WondersStorage {
  static const String _prefsKey = 'wonders_assignments_v1';
  static const String metaParentId = '__wonders_meta__';
  static const String metaRecordId = '__wonders__state';

  static bool isMetaRecord(CustomAlbumRecord ca) {
    return ca.parentId == metaParentId || ca.id == metaRecordId || ca.id.startsWith('__wonders__');
  }

  static Map<String, WonderUserState> decodeMap(String raw) {
    if (raw.isEmpty) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map(
      (k, v) => MapEntry(k, WonderUserState.fromJson(v as Map<String, dynamic>)),
    );
  }

  static String encodeMap(Map<String, WonderUserState> states) {
    return jsonEncode(states.map((k, v) => MapEntry(k, v.toJson())));
  }

  static Map<String, WonderUserState> parseFromCustomAlbums(List<CustomAlbumRecord> records) {
    for (final ca in records.reversed) {
      if (ca.id == metaRecordId || ca.parentId == metaParentId) {
        if (ca.isDeleted) return {};
        try {
          return decodeMap(ca.name);
        } catch (_) {
          return {};
        }
      }
    }
    return {};
  }

  static Future<Map<String, WonderUserState>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return {};
      return decodeMap(raw);
    } catch (_) {
      return {};
    }
  }

  static Future<void> save(Map<String, WonderUserState> states, {bool pushCloud = true}) async {
    final encoded = encodeMap(states);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, encoded);
    } catch (_) {}
    if (pushCloud) {
      try {
        await CloudSyncService.createCustomAlbum(
          id: metaRecordId,
          name: encoded,
          parentId: metaParentId,
          isFolder: false,
          isDeleted: false,
        );
      } catch (_) {}
    }
  }

  /// Synchronise l'état des merveilles entre le cache local et Supabase Cloud
  /// sans écraser les assignations locales créées avant la sync cloud.
  static Future<Map<String, WonderUserState>> syncFromCloud(List<CustomAlbumRecord> records) async {
    final local = await load();
    final cloud = parseFromCustomAlbums(records);

    if (cloud.isEmpty && local.isNotEmpty) {
      // Migration automatique local -> cloud
      await save(local, pushCloud: true);
      return local;
    }
    if (local.isEmpty && cloud.isNotEmpty) {
      await save(cloud, pushCloud: false);
      return cloud;
    }

    // Fusion non destructive (union des photos assignées + conservation des champs définis)
    final merged = Map<String, WonderUserState>.from(cloud);
    bool needsCloudPush = false;
    for (final entry in local.entries) {
      final c = merged[entry.key];
      final l = entry.value;
      if (c == null) {
        merged[entry.key] = l;
        needsCloudPush = true;
      } else {
        final unionIds = <int>{...c.assignedPhotoIds, ...l.assignedPhotoIds}.toList();
        if (unionIds.length > c.assignedPhotoIds.length ||
            (l.manualVisited && !c.manualVisited) ||
            (l.assignedAlbumId != null && c.assignedAlbumId == null && !c.albumUnlinked) ||
            (l.coverPhotoId != null && c.coverPhotoId == null)) {
          merged[entry.key] = c.copyWith(
            manualVisited: c.manualVisited || l.manualVisited,
            assignedAlbumId: c.assignedAlbumId ?? (c.albumUnlinked ? null : l.assignedAlbumId),
            assignedPhotoIds: unionIds,
            coverPhotoId: c.coverPhotoId ?? l.coverPhotoId,
          );
          needsCloudPush = true;
        }
      }
    }

    await save(merged, pushCloud: needsCloudPush);
    return merged;
  }
}

double haversineKm(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371.0;
  final dLat = (lat2 - lat1) * math.pi / 180.0;
  final dLon = (lon2 - lon1) * math.pi / 180.0;
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1 * math.pi / 180.0) *
          math.cos(lat2 * math.pi / 180.0) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

bool wonderMatchesAlbumName(WorldWonder wonder, String albumName) {
  final trimmed = albumName.trim();
  if (trimmed.isEmpty) return false;
  for (final kw in wonder.keywords) {
    final pattern = RegExp(
      '(?<![\\p{L}\\p{N}])${RegExp.escape(kw)}(?![\\p{L}\\p{N}])',
      caseSensitive: false,
      unicode: true,
    );
    if (pattern.hasMatch(trimmed)) return true;
  }
  return false;
}

class WonderDetailSheet extends StatefulWidget {
  final WonderEvaluation evaluation;
  final List<WonderAlbumOption> availableAlbums;
  final ScrollController scrollController;
  final void Function(WonderUserState newState) onUpdateState;
  final void Function(String albumId) onOpenAlbum;
  final VoidCallback onClose;

  const WonderDetailSheet({
    super.key,
    required this.evaluation,
    required this.availableAlbums,
    required this.scrollController,
    required this.onUpdateState,
    required this.onOpenAlbum,
    required this.onClose,
  });

  @override
  State<WonderDetailSheet> createState() => _WonderDetailSheetState();
}

class _CarouselScrollBehavior extends MaterialScrollBehavior {
  const _CarouselScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.unknown,
      };
}

class _WonderCarouselSlide {
  final bool isPresentation;
  final WonderPhotoPreview? photo;

  const _WonderCarouselSlide.presentation()
      : isPresentation = true,
        photo = null;

  const _WonderCarouselSlide.userPhoto(WonderPhotoPreview this.photo)
      : isPresentation = false;
}

class _WonderDetailSheetState extends State<WonderDetailSheet> {
  final PageController _carouselCtrl = PageController(viewportFraction: 1.0);
  int _carouselIndex = 0;

  @override
  void dispose() {
    _carouselCtrl.dispose();
    super.dispose();
  }

  void _goToSlide(int index, int total) {
    if (total <= 0) return;
    final clamped = index.clamp(0, total - 1);
    setState(() => _carouselIndex = clamped);
    if (_carouselCtrl.hasClients) {
      _carouselCtrl.animateToPage(
        clamped,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _pickAlbum() async {
    String query = '';
    final picked = await showDialog<WonderAlbumOption>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final q = query.trim().toLowerCase();
          final filtered = q.isEmpty
              ? widget.availableAlbums
              : widget.availableAlbums
                  .where((a) => a.name.toLowerCase().contains(q))
                  .toList();
          return AlertDialog(
            title: const Text('Associer un album', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            content: SizedBox(
              width: 360,
              height: 380,
              child: Column(
                children: [
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Rechercher un album...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onChanged: (v) => setDialogState(() => query = v),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(child: Text('Aucun album trouvé', style: TextStyle(color: Color(0xFF64748B))))
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (_, idx) {
                              final alb = filtered[idx];
                              return ListTile(
                                dense: true,
                                leading: const Icon(Icons.photo_album_outlined, color: Color(0xFFF97316), size: 20),
                                title: Text(alb.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                                trailing: Text('${alb.count}', style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                                onTap: () => Navigator.of(ctx).pop(alb),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Annuler'),
              ),
            ],
          );
        },
      ),
    );

    if (picked != null) {
      widget.onUpdateState(
        WonderUserState(
          manualVisited: true,
          assignedAlbumId: picked.id,
          assignedPhotoIds: widget.evaluation.assignedPhotoIds,
          coverPhotoId: widget.evaluation.coverPhotoId,
          useDefaultCover: widget.evaluation.useDefaultCover,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final eval = widget.evaluation;
    final w = eval.wonder;
    final categoryColor = switch (w.category) {
      WonderCategory.modern => const Color(0xFFF97316),
      WonderCategory.nature => const Color(0xFF059669),
      WonderCategory.ancient => const Color(0xFF0E7490),
    };
    final categoryLabel = switch (w.category) {
      WonderCategory.modern => 'Merveille Moderne',
      WonderCategory.nature => '🌿 Merveille de la Nature',
      WonderCategory.ancient => 'Merveille Antique',
    };

    return ListView(
      controller: widget.scrollController,
      padding: EdgeInsets.zero,
      children: [
        Stack(
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              child: SizedBox(
                height: 200,
                width: double.infinity,
                child: WonderCoverImage(
                  wonder: w,
                  userPhotoUrl: eval.resolvedCoverUrl,
                  fallbackFlagSize: 56,
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.12),
                      Colors.black.withValues(alpha: 0.72),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 12,
              top: 12,
              child: CircleAvatar(
                radius: 17,
                backgroundColor: Colors.black.withValues(alpha: 0.45),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.close, color: Colors.white, size: 18),
                  onPressed: widget.onClose,
                ),
              ),
            ),
            Positioned(
              left: 16,
              top: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: categoryColor,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  categoryLabel,
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${w.flag} ${w.name}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${w.locationName} · ${w.era}',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: eval.isVisited
                          ? const Color(0xFF10B981).withValues(alpha: 0.14)
                          : const Color(0xFF64748B).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: eval.isVisited ? const Color(0xFF10B981) : const Color(0xFFCBD5E1),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          eval.isVisited ? Icons.check_circle_rounded : Icons.explore_outlined,
                          size: 15,
                          color: eval.isVisited ? const Color(0xFF059669) : const Color(0xFF64748B),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          eval.isVisited
                              ? 'Visitée (${eval.validationSource ?? 'Validée'})'
                              : 'À découvrir',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: eval.isVisited ? const Color(0xFF059669) : const Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'État : ${w.status}',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                w.description,
                style: const TextStyle(fontSize: 13.5, height: 1.5, color: Color(0xFF334155)),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickAlbum,
                    icon: const Icon(Icons.link_rounded, size: 17),
                    label: Text(
                      eval.linkedAlbumName != null ? 'Changer d\'album' : 'Associer un album',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  if (eval.linkedAlbumId != null)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF97316),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => widget.onOpenAlbum(eval.linkedAlbumId!),
                      icon: const Icon(Icons.photo_library_outlined, size: 17),
                      label: Text(
                        'Ouvrir : ${eval.linkedAlbumName ?? 'l\'album'}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  if (eval.linkedAlbumId != null)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(color: Color(0xFFFCA5A5)),
                      ),
                      onPressed: () => widget.onUpdateState(
                        WonderUserState(
                          manualVisited: false,
                          assignedAlbumId: null,
                          albumUnlinked: true,
                          assignedPhotoIds: eval.assignedPhotoIds,
                          coverPhotoId: eval.coverPhotoId,
                          useDefaultCover: eval.useDefaultCover,
                        ),
                      ),
                      icon: const Icon(Icons.link_off_rounded, size: 17),
                      label: const Text(
                        'Dissocier l\'album',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () => widget.onUpdateState(
                      WonderUserState(
                        manualVisited: !eval.isVisited,
                        assignedAlbumId: eval.linkedAlbumId,
                        albumUnlinked: eval.linkedAlbumId == null,
                        assignedPhotoIds: eval.assignedPhotoIds,
                        coverPhotoId: eval.coverPhotoId,
                        useDefaultCover: eval.useDefaultCover,
                      ),
                    ),
                    icon: Icon(
                      eval.isVisited ? Icons.remove_done_rounded : Icons.done_all_rounded,
                      size: 17,
                    ),
                    label: Text(
                      eval.isVisited ? 'Retirer validation' : 'Marquer visitée',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Builder(
                builder: (carouselCtx) {
                  final slides = <_WonderCarouselSlide>[
                    const _WonderCarouselSlide.presentation(),
                    ...eval.photos.map(_WonderCarouselSlide.userPhoto),
                  ];
                  final safeIndex = _carouselIndex.clamp(0, slides.length - 1);
                  final activeCoverPhotoId = eval.resolvedCoverPhoto?.id;

                  bool isSlideCover(_WonderCarouselSlide slide) {
                    if (slide.isPresentation) return eval.isDefaultCoverActive;
                    return !eval.isDefaultCoverActive && slide.photo!.id == activeCoverPhotoId;
                  }

                  void setSlideAsCover(_WonderCarouselSlide slide) {
                    if (slide.isPresentation) {
                      widget.onUpdateState(
                        WonderUserState(
                          manualVisited: eval.isVisited,
                          assignedAlbumId: eval.linkedAlbumId,
                          albumUnlinked: eval.linkedAlbumId == null,
                          assignedPhotoIds: eval.assignedPhotoIds,
                          coverPhotoId: null,
                          useDefaultCover: true,
                        ),
                      );
                    } else {
                      widget.onUpdateState(
                        WonderUserState(
                          manualVisited: eval.isVisited,
                          assignedAlbumId: eval.linkedAlbumId,
                          albumUnlinked: eval.linkedAlbumId == null,
                          assignedPhotoIds: eval.assignedPhotoIds,
                          coverPhotoId: slide.photo!.id,
                          useDefaultCover: false,
                        ),
                      );
                    }
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            eval.photos.isEmpty
                                ? 'Galerie (1 photo de présentation)'
                                : 'Galerie (${slides.length} photos · ${eval.photos.length} perso)',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          Text(
                            '${safeIndex + 1} / ${slides.length}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          height: 220,
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ScrollConfiguration(
                                behavior: const _CarouselScrollBehavior(),
                                child: PageView.builder(
                                  controller: _carouselCtrl,
                                  itemCount: slides.length,
                                  onPageChanged: (i) => setState(() => _carouselIndex = i),
                                  itemBuilder: (_, idx) {
                                    final slide = slides[idx];
                                    final slideIsCover = isSlideCover(slide);
                                    final userPhoto = slide.photo;
                                    final isManuallyAssigned =
                                        userPhoto != null && eval.assignedPhotoIds.contains(userPhoto.id);
                                    final userUrl = userPhoto?.largePreviewUrl ?? userPhoto?.thumbnailUrl;

                                    return Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Container(
                                          color: const Color(0xFFF1F5F9),
                                          child: slide.isPresentation
                                              ? WonderCoverImage(
                                                  wonder: w,
                                                  userPhotoUrl: null,
                                                  fit: BoxFit.cover,
                                                  fallbackFlagSize: 48,
                                                )
                                              : (userUrl != null
                                                  ? Image.network(
                                                      userUrl,
                                                      fit: BoxFit.cover,
                                                      errorBuilder: (_, __, ___) => const Center(
                                                        child: Icon(
                                                          Icons.broken_image_outlined,
                                                          size: 32,
                                                          color: Color(0xFF94A3B8),
                                                        ),
                                                      ),
                                                    )
                                                  : const Center(
                                                      child: Icon(
                                                        Icons.photo_outlined,
                                                        size: 32,
                                                        color: Color(0xFF94A3B8),
                                                      ),
                                                    )),
                                        ),
                                        // Dégradé bas discret pour lisibilité des boutons
                                        Positioned(
                                          left: 0,
                                          right: 0,
                                          bottom: 0,
                                          height: 64,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                                  Colors.transparent,
                                                  Colors.black.withValues(alpha: 0.65),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                        // Badge type de photo en haut à gauche
                                        Positioned(
                                          top: 8,
                                          left: 8,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.55),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Text(
                                              slide.isPresentation
                                                  ? 'Photo de présentation'
                                                  : (userPhoto!.captureDate.length >= 10
                                                      ? userPhoto.captureDate.substring(0, 10)
                                                      : 'Photo personnelle'),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                        // Bouton retirer si assignée manuellement
                                        if (isManuallyAssigned)
                                          Positioned(
                                            top: 8,
                                            right: 8,
                                            child: Material(
                                              color: Colors.black.withValues(alpha: 0.55),
                                              shape: const CircleBorder(),
                                              child: InkWell(
                                                customBorder: const CircleBorder(),
                                                onTap: () {
                                                  final nextIds = eval.assignedPhotoIds
                                                      .where((id) => id != userPhoto.id)
                                                      .toList();
                                                  final removedWasCover = eval.coverPhotoId == userPhoto.id;
                                                  widget.onUpdateState(
                                                    WonderUserState(
                                                      manualVisited: eval.isVisited,
                                                      assignedAlbumId: eval.linkedAlbumId,
                                                      albumUnlinked: eval.linkedAlbumId == null,
                                                      assignedPhotoIds: nextIds,
                                                      coverPhotoId: removedWasCover ? null : eval.coverPhotoId,
                                                      useDefaultCover: eval.useDefaultCover,
                                                    ),
                                                  );
                                                  if (_carouselIndex >= slides.length - 1 && _carouselIndex > 0) {
                                                    _goToSlide(_carouselIndex - 1, slides.length - 1);
                                                  }
                                                },
                                                child: const Tooltip(
                                                  message: 'Retirer cette photo du carrousel',
                                                  child: Padding(
                                                    padding: EdgeInsets.all(6),
                                                    child: Icon(Icons.close_rounded, size: 15, color: Colors.white),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        // Bouton / badge Couverture en bas à gauche
                                        Positioned(
                                          left: 10,
                                          bottom: 10,
                                          child: slideIsCover
                                              ? Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFFF59E0B),
                                                    borderRadius: BorderRadius.circular(20),
                                                  ),
                                                  child: const Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      Icon(Icons.star_rounded, size: 14, color: Colors.white),
                                                      SizedBox(width: 4),
                                                      Text(
                                                        'Couverture',
                                                        style: TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 11.5,
                                                          fontWeight: FontWeight.w700,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                )
                                              : Material(
                                                  color: Colors.black.withValues(alpha: 0.6),
                                                  borderRadius: BorderRadius.circular(20),
                                                  child: InkWell(
                                                    borderRadius: BorderRadius.circular(20),
                                                    onTap: () => setSlideAsCover(slide),
                                                    child: const Padding(
                                                      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                                      child: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          Icon(Icons.star_outline_rounded, size: 14, color: Colors.white),
                                                          SizedBox(width: 4),
                                                          Text(
                                                            'Définir en couverture',
                                                            style: TextStyle(
                                                              color: Colors.white,
                                                              fontSize: 11.5,
                                                              fontWeight: FontWeight.w600,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                              // Flèche précédente
                              if (slides.length > 1 && safeIndex > 0)
                                Positioned(
                                  left: 8,
                                  top: 0,
                                  bottom: 0,
                                  child: Center(
                                    child: Material(
                                      color: Colors.black.withValues(alpha: 0.48),
                                      shape: const CircleBorder(),
                                      child: IconButton(
                                        tooltip: 'Photo précédente',
                                        constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                                        padding: EdgeInsets.zero,
                                        icon: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 22),
                                        onPressed: () => _goToSlide(safeIndex - 1, slides.length),
                                      ),
                                    ),
                                  ),
                                ),
                              // Flèche suivante
                              if (slides.length > 1 && safeIndex < slides.length - 1)
                                Positioned(
                                  right: 8,
                                  top: 0,
                                  bottom: 0,
                                  child: Center(
                                    child: Material(
                                      color: Colors.black.withValues(alpha: 0.48),
                                      shape: const CircleBorder(),
                                      child: IconButton(
                                        tooltip: 'Photo suivante',
                                        constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                                        padding: EdgeInsets.zero,
                                        icon: const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 22),
                                        onPressed: () => _goToSlide(safeIndex + 1, slides.length),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      // Bandeau de miniatures cliquables
                      if (slides.length > 1) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 54,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: slides.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final slide = slides[idx];
                              final isCurrent = idx == safeIndex;
                              final isCover = isSlideCover(slide);
                              final thumbUrl = slide.photo?.thumbnailUrl ?? slide.photo?.largePreviewUrl;
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => _goToSlide(idx, slides.length),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  width: 68,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isCurrent ? const Color(0xFFF97316) : const Color(0xFFE2E8F0),
                                      width: isCurrent ? 2.5 : 1.0,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        if (slide.isPresentation)
                                          WonderCoverImage(
                                            wonder: w,
                                            userPhotoUrl: null,
                                            fit: BoxFit.cover,
                                            fallbackFlagSize: 18,
                                          )
                                        else if (thumbUrl != null)
                                          Image.network(
                                            thumbUrl,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) => const Icon(
                                              Icons.photo_outlined,
                                              size: 18,
                                              color: Color(0xFF94A3B8),
                                            ),
                                          )
                                        else
                                          const Icon(Icons.photo_outlined, size: 18, color: Color(0xFF94A3B8)),
                                        if (isCover)
                                          Positioned(
                                            top: 3,
                                            right: 3,
                                            child: Container(
                                              padding: const EdgeInsets.all(2),
                                              decoration: const BoxDecoration(
                                                color: Color(0xFFF59E0B),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(Icons.star_rounded, size: 10, color: Colors.white),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      if (eval.photos.isEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF7E8),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFF1E6D2)),
                          ),
                          child: const Text(
                            'Ajoutez vos propres photos en associant un album ou via la sélection multiple (« Merveille ») pour enrichir ce carrousel.',
                            style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<String?> showAssignWonderDialog(
  BuildContext context, {
  required int photoId,
  required Map<String, WonderUserState> wonderStates,
  String? photoTitle,
}) {
  String query = '';
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final q = query.trim().toLowerCase();
        final filtered = q.isEmpty
            ? kWorldWonders
            : kWorldWonders
                .where(
                  (w) =>
                      w.name.toLowerCase().contains(q) ||
                      w.countryName.toLowerCase().contains(q) ||
                      w.locationName.toLowerCase().contains(q),
                )
                .toList();
        final modern = filtered.where((w) => w.category == WonderCategory.modern).toList();
        final nature = filtered.where((w) => w.category == WonderCategory.nature).toList();
        final ancient = filtered.where((w) => w.category == WonderCategory.ancient).toList();

        Widget buildWonderTile(WorldWonder w) {
          final state = wonderStates[w.id];
          final assignedIds = state?.assignedPhotoIds ?? const <int>[];
          final isAssigned = assignedIds.contains(photoId);
          return ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            tileColor: isAssigned ? const Color(0xFFFFF7ED) : null,
            leading: Text(w.flag, style: const TextStyle(fontSize: 22)),
            title: Text(
              w.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: isAssigned ? FontWeight.w700 : FontWeight.w600,
                color: const Color(0xFF1E293B),
              ),
            ),
            subtitle: Text(
              assignedIds.isNotEmpty
                  ? '${w.locationName} · ${assignedIds.length} photo(s) assignée(s)'
                  : w.locationName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
            ),
            trailing: isAssigned
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF10B981)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF059669)),
                        SizedBox(width: 4),
                        Text(
                          'Carrousel',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF059669)),
                        ),
                      ],
                    ),
                  )
                : const Icon(Icons.add_circle_outline_rounded, size: 20, color: Color(0xFFF97316)),
            onTap: () => Navigator.of(ctx).pop(w.id),
          );
        }

        return AlertDialog(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Row(
                children: [
                  Icon(Icons.account_balance_rounded, color: Color(0xFFF97316), size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Assigner à une merveille',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              if (photoTitle != null && photoTitle.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  photoTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.normal, color: Color(0xFF64748B)),
                ),
              ],
            ],
          ),
          content: SizedBox(
            width: 390,
            height: 430,
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Rechercher une merveille...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onChanged: (v) => setDialogState(() => query = v),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(
                          child: Text(
                            'Aucune merveille trouvée',
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        )
                      : ListView(
                          children: [
                            if (modern.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.fromLTRB(6, 4, 6, 4),
                                child: Text(
                                  '7 NOUVELLES MERVEILLES DU MONDE',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: Color(0xFFF97316),
                                  ),
                                ),
                              ),
                              ...modern.map(buildWonderTile),
                            ],
                            if (nature.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.fromLTRB(6, 12, 6, 4),
                                child: Text(
                                  '7 NOUVELLES MERVEILLES DE LA NATURE',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                              ),
                              ...nature.map(buildWonderTile),
                            ],
                            if (ancient.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.fromLTRB(6, 12, 6, 4),
                                child: Text(
                                  '7 MERVEILLES DU MONDE ANTIQUE',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: Color(0xFF0E7490),
                                  ),
                                ),
                              ),
                              ...ancient.map(buildWonderTile),
                            ],
                          ],
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Fermer'),
            ),
          ],
        );
      },
    ),
  );
}

Future<String?> showAssignWonderToAlbumDialog(
  BuildContext context, {
  required String albumId,
  required String albumName,
  required Map<String, WonderUserState> wonderStates,
}) {
  String query = '';
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final q = query.trim().toLowerCase();
        final filtered = q.isEmpty
            ? kWorldWonders
            : kWorldWonders
                .where(
                  (w) =>
                      w.name.toLowerCase().contains(q) ||
                      w.countryName.toLowerCase().contains(q) ||
                      w.locationName.toLowerCase().contains(q),
                )
                .toList();
        final modern = filtered.where((w) => w.category == WonderCategory.modern).toList();
        final nature = filtered.where((w) => w.category == WonderCategory.nature).toList();
        final ancient = filtered.where((w) => w.category == WonderCategory.ancient).toList();

        Widget buildWonderTile(WorldWonder w) {
          final isAssigned = wonderStates[w.id]?.assignedAlbumId == albumId;
          return ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            tileColor: isAssigned ? const Color(0xFFECFDF5) : null,
            leading: Text(w.flag, style: const TextStyle(fontSize: 22)),
            title: Text(
              w.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: isAssigned ? FontWeight.w700 : FontWeight.w600,
                color: const Color(0xFF1E293B),
              ),
            ),
            subtitle: Text(
              w.locationName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
            ),
            trailing: isAssigned
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF10B981)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF059669)),
                        SizedBox(width: 4),
                        Text(
                          'Associé',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF059669)),
                        ),
                      ],
                    ),
                  )
                : const Icon(Icons.add_circle_outline_rounded, size: 20, color: Color(0xFFF97316)),
            onTap: () => Navigator.of(ctx).pop(w.id),
          );
        }

        return AlertDialog(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Row(
                children: [
                  Icon(Icons.public_rounded, color: Color(0xFF059669), size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Assigner cet album à une merveille',
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                albumName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.normal, color: Color(0xFF64748B)),
              ),
            ],
          ),
          content: SizedBox(
            width: 390,
            height: 430,
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Rechercher une merveille...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onChanged: (v) => setDialogState(() => query = v),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: filtered.isEmpty
                      ? const Center(
                          child: Text(
                            'Aucune merveille trouvée',
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        )
                      : ListView(
                          children: [
                            if (nature.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.fromLTRB(6, 4, 6, 4),
                                child: Text(
                                  '7 NOUVELLES MERVEILLES DE LA NATURE',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: Color(0xFF059669),
                                  ),
                                ),
                              ),
                              ...nature.map(buildWonderTile),
                            ],
                            if (modern.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.fromLTRB(6, 12, 6, 4),
                                child: Text(
                                  '7 NOUVELLES MERVEILLES DU MONDE',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: Color(0xFFF97316),
                                  ),
                                ),
                              ),
                              ...modern.map(buildWonderTile),
                            ],
                            if (ancient.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.fromLTRB(6, 12, 6, 4),
                                child: Text(
                                  '7 MERVEILLES DU MONDE ANTIQUE',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: Color(0xFF0E7490),
                                  ),
                                ),
                              ),
                              ...ancient.map(buildWonderTile),
                            ],
                          ],
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Fermer'),
            ),
          ],
        );
      },
    ),
  );
}
