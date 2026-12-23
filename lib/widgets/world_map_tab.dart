import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'france_map.dart';
import 'travel_journal.dart';
import 'world_wonders.dart';

class WorldCountryMeta {
  final String iso3;
  final String nameFr;
  final String flag;
  final String continent;
  final String capital;
  final String population;
  final List<String> aliases;

  const WorldCountryMeta({
    required this.iso3,
    required this.nameFr,
    required this.flag,
    required this.continent,
    required this.capital,
    required this.population,
    this.aliases = const [],
  });
}

class CountryAlbumSummary {
  final String albumId;
  final String name;
  final String? dateHint;
  final String? dateRange;
  final String? coverThumbUrl;
  final int sortTimestamp;
  final String sourceLabel; // e.g. "Pays" or "Années"
  final int photoCount;
  final int videoCount;
  final bool isFolder;

  const CountryAlbumSummary({
    required this.albumId,
    required this.name,
    this.dateHint,
    this.dateRange,
    this.coverThumbUrl,
    this.sortTimestamp = 0,
    this.sourceLabel = 'Pays',
    required this.photoCount,
    required this.videoCount,
    this.isFolder = false,
  });
}

class CountrySlideshowPhoto {
  final int id;
  final String filename;
  final String? thumbnailUrl;
  final String? largePreviewUrl;
  final String? captureDate;

  const CountrySlideshowPhoto({
    required this.id,
    required this.filename,
    this.thumbnailUrl,
    this.largePreviewUrl,
    this.captureDate,
  });
}

class CountryVisitStats {
  final WorldCountryMeta meta;
  final int photoCount;
  final int videoCount;
  final CountryAlbumSummary? discoveryAlbum; // Album "02 - Pays" (découverte sans personnes)
  final List<CountryAlbumSummary> albums; // Albums de voyages (Années / Thématiques) triés du plus récent au plus vieux
  final List<CountrySlideshowPhoto> slideshowPhotos;

  const CountryVisitStats({
    required this.meta,
    required this.photoCount,
    required this.videoCount,
    this.discoveryAlbum,
    required this.albums,
    this.slideshowPhotos = const [],
  });

  int get totalMedia => photoCount + videoCount;
}

class MapGeoPhoto {
  final int id;
  final double latitude;
  final double longitude;
  final String? country;
  final String? city;
  final String captureDate;
  final String? thumbnailUrl;

  const MapGeoPhoto({
    required this.id,
    required this.latitude,
    required this.longitude,
    this.country,
    this.city,
    this.captureDate = '',
    this.thumbnailUrl,
  });
}

const List<WorldCountryMeta> kWorldCountries = [
  WorldCountryMeta(iso3: 'AFG', nameFr: 'Afghanistan', flag: '🇦🇫', continent: 'Asie', capital: 'Kaboul', population: '42 M'),
  WorldCountryMeta(iso3: 'ZAF', nameFr: 'Afrique du Sud', flag: '🇿🇦', continent: 'Afrique', capital: 'Pretoria', population: '60 M', aliases: ['South Africa']),
  WorldCountryMeta(iso3: 'ALB', nameFr: 'Albanie', flag: '🇦🇱', continent: 'Europe', capital: 'Tirana', population: '2,8 M', aliases: ['Albania']),
  WorldCountryMeta(iso3: 'DZA', nameFr: 'Algérie', flag: '🇩🇿', continent: 'Afrique', capital: 'Alger', population: '45 M', aliases: ['Algeria']),
  WorldCountryMeta(iso3: 'DEU', nameFr: 'Allemagne', flag: '🇩🇪', continent: 'Europe', capital: 'Berlin', population: '84 M', aliases: ['Germany']),
  WorldCountryMeta(iso3: 'SAU', nameFr: 'Arabie saoudite', flag: '🇸🇦', continent: 'Asie', capital: 'Riyad', population: '36 M', aliases: ['Saudi Arabia']),
  WorldCountryMeta(iso3: 'ARG', nameFr: 'Argentine', flag: '🇦🇷', continent: 'Amériques', capital: 'Buenos Aires', population: '46 M', aliases: ['Argentina']),
  WorldCountryMeta(iso3: 'ARM', nameFr: 'Arménie', flag: '🇦🇲', continent: 'Asie', capital: 'Erevan', population: '2,8 M'),
  WorldCountryMeta(iso3: 'AUS', nameFr: 'Australie', flag: '🇦🇺', continent: 'Océanie', capital: 'Canberra', population: '26 M', aliases: ['Australia']),
  WorldCountryMeta(iso3: 'AUT', nameFr: 'Autriche', flag: '🇦🇹', continent: 'Europe', capital: 'Vienne', population: '9,1 M', aliases: ['Austria']),
  WorldCountryMeta(iso3: 'BEL', nameFr: 'Belgique', flag: '🇧🇪', continent: 'Europe', capital: 'Bruxelles', population: '11,7 M', aliases: ['Belgium']),
  WorldCountryMeta(iso3: 'BOL', nameFr: 'Bolivie', flag: '🇧🇴', continent: 'Amériques', capital: 'Sucre / La Paz', population: '12,2 M'),
  WorldCountryMeta(iso3: 'BIH', nameFr: 'Bosnie-Herzégovine', flag: '🇧🇦', continent: 'Europe', capital: 'Sarajevo', population: '3,2 M'),
  WorldCountryMeta(iso3: 'BRA', nameFr: 'Brésil', flag: '🇧🇷', continent: 'Amériques', capital: 'Brasilia', population: '215 M', aliases: ['Brazil', 'Bresil']),
  WorldCountryMeta(iso3: 'BGR', nameFr: 'Bulgarie', flag: '🇧🇬', continent: 'Europe', capital: 'Sofia', population: '6,5 M', aliases: ['Bulgaria']),
  WorldCountryMeta(iso3: 'KHM', nameFr: 'Cambodge', flag: '🇰🇭', continent: 'Asie', capital: 'Phnom Penh', population: '17 M', aliases: ['Cambodia']),
  WorldCountryMeta(iso3: 'CMR', nameFr: 'Cameroun', flag: '🇨🇲', continent: 'Afrique', capital: 'Yaoundé', population: '28 M'),
  WorldCountryMeta(iso3: 'CAN', nameFr: 'Canada', flag: '🇨🇦', continent: 'Amériques', capital: 'Ottawa', population: '40 M'),
  WorldCountryMeta(iso3: 'CPV', nameFr: 'Cap-Vert', flag: '🇨🇻', continent: 'Afrique', capital: 'Praia', population: '0,6 M', aliases: ['Cap Vert', 'Cape Verde']),
  WorldCountryMeta(iso3: 'CHL', nameFr: 'Chili', flag: '🇨🇱', continent: 'Amériques', capital: 'Santiago', population: '19,6 M', aliases: ['Chile']),
  WorldCountryMeta(iso3: 'CHN', nameFr: 'Chine', flag: '🇨🇳', continent: 'Asie', capital: 'Pékin', population: '1,41 Md', aliases: ['China']),
  WorldCountryMeta(iso3: 'CYP', nameFr: 'Chypre', flag: '🇨🇾', continent: 'Europe', capital: 'Nicosie', population: '1,3 M', aliases: ['Cyprus']),
  WorldCountryMeta(iso3: 'COL', nameFr: 'Colombie', flag: '🇨🇴', continent: 'Amériques', capital: 'Bogota', population: '52 M', aliases: ['Colombia']),
  WorldCountryMeta(iso3: 'KOR', nameFr: 'Corée du Sud', flag: '🇰🇷', continent: 'Asie', capital: 'Séoul', population: '51,7 M', aliases: ['South Korea']),
  WorldCountryMeta(iso3: 'CRI', nameFr: 'Costa Rica', flag: '🇨🇷', continent: 'Amériques', capital: 'San José', population: '5,2 M'),
  WorldCountryMeta(iso3: 'HRV', nameFr: 'Croatie', flag: '🇭🇷', continent: 'Europe', capital: 'Zagreb', population: '3,9 M', aliases: ['Croatia']),
  WorldCountryMeta(iso3: 'CUB', nameFr: 'Cuba', flag: '🇨🇺', continent: 'Amériques', capital: 'La Havane', population: '11 M'),
  WorldCountryMeta(iso3: 'DNK', nameFr: 'Danemark', flag: '🇩🇰', continent: 'Europe', capital: 'Copenhague', population: '5,9 M', aliases: ['Denmark']),
  WorldCountryMeta(iso3: 'EGY', nameFr: 'Égypte', flag: '🇪🇬', continent: 'Afrique', capital: 'Le Caire', population: '111 M', aliases: ['Egypte', 'Egypt']),
  WorldCountryMeta(iso3: 'ARE', nameFr: 'Émirats arabes unis', flag: '🇦🇪', continent: 'Asie', capital: 'Abou Dabi', population: '9,5 M', aliases: ['Dubai', 'UAE']),
  WorldCountryMeta(iso3: 'ECU', nameFr: 'Équateur', flag: '🇪🇨', continent: 'Amériques', capital: 'Quito', population: '18 M'),
  WorldCountryMeta(iso3: 'ESP', nameFr: 'Espagne', flag: '🇪🇸', continent: 'Europe', capital: 'Madrid', population: '48 M', aliases: ['Spain', 'Canaries', 'Grand Canaria', 'Baléares', 'Baleares', 'Tenerife', 'Majorque']),
  WorldCountryMeta(iso3: 'EST', nameFr: 'Estonie', flag: '🇪🇪', continent: 'Europe', capital: 'Tallinn', population: '1,3 M'),
  WorldCountryMeta(iso3: 'USA', nameFr: 'États-Unis', flag: '🇺🇸', continent: 'Amériques', capital: 'Washington D.C.', population: '335 M', aliases: ['Etats-Unis', 'USA', 'United States']),
  WorldCountryMeta(iso3: 'ETH', nameFr: 'Éthiopie', flag: '🇪🇹', continent: 'Afrique', capital: 'Addis-Abeba', population: '126 M'),
  WorldCountryMeta(iso3: 'FIN', nameFr: 'Finlande', flag: '🇫🇮', continent: 'Europe', capital: 'Helsinki', population: '5,6 M', aliases: ['Finland']),
  WorldCountryMeta(iso3: 'FRA', nameFr: 'France', flag: '🇫🇷', continent: 'Europe', capital: 'Paris', population: '68 M', aliases: ['Loire', 'Paris', 'Vendée', 'Vendee', 'Corse', 'Bretagne']),
  WorldCountryMeta(iso3: 'GEO', nameFr: 'Géorgie', flag: '🇬🇪', continent: 'Asie', capital: 'Tbilissi', population: '3,7 M'),
  WorldCountryMeta(iso3: 'GRC', nameFr: 'Grèce', flag: '🇬🇷', continent: 'Europe', capital: 'Athènes', population: '10,4 M', aliases: ['Grece', 'Greece', 'Rhodes', 'Crète', 'Crete', 'Santorin']),
  WorldCountryMeta(iso3: 'GTM', nameFr: 'Guatemala', flag: '🇬🇹', continent: 'Amériques', capital: 'Guatemala', population: '18 M'),
  WorldCountryMeta(iso3: 'HUN', nameFr: 'Hongrie', flag: '🇭🇺', continent: 'Europe', capital: 'Budapest', population: '9,6 M', aliases: ['Hungary']),
  WorldCountryMeta(iso3: 'MUS', nameFr: 'Île Maurice', flag: '🇲🇺', continent: 'Afrique', capital: 'Port-Louis', population: '1,3 M', aliases: ['Maurice', 'Mauritius']),
  WorldCountryMeta(iso3: 'IND', nameFr: 'Inde', flag: '🇮🇳', continent: 'Asie', capital: 'New Delhi', population: '1,43 Md', aliases: ['India']),
  WorldCountryMeta(iso3: 'IDN', nameFr: 'Indonésie', flag: '🇮🇩', continent: 'Asie', capital: 'Jakarta', population: '277 M', aliases: ['Indonesia', 'Bali']),
  WorldCountryMeta(iso3: 'IRL', nameFr: 'Irlande', flag: '🇮🇪', continent: 'Europe', capital: 'Dublin', population: '5,2 M', aliases: ['Ireland']),
  WorldCountryMeta(iso3: 'ISL', nameFr: 'Islande', flag: '🇮🇸', continent: 'Europe', capital: 'Reykjavik', population: '0,4 M', aliases: ['Iceland']),
  WorldCountryMeta(iso3: 'ISR', nameFr: 'Israël', flag: '🇮🇱', continent: 'Asie', capital: 'Jérusalem', population: '9,7 M'),
  WorldCountryMeta(iso3: 'ITA', nameFr: 'Italie', flag: '🇮🇹', continent: 'Europe', capital: 'Rome', population: '59 M', aliases: ['Italy', 'Rome', 'Venise', 'Sicile']),
  WorldCountryMeta(iso3: 'JPN', nameFr: 'Japon', flag: '🇯🇵', continent: 'Asie', capital: 'Tokyo', population: '124 M', aliases: ['Japan']),
  WorldCountryMeta(iso3: 'JOR', nameFr: 'Jordanie', flag: '🇯🇴', continent: 'Asie', capital: 'Amman', population: '11,3 M', aliases: ['Jordan']),
  WorldCountryMeta(iso3: 'KEN', nameFr: 'Kenya', flag: '🇰🇪', continent: 'Afrique', capital: 'Nairobi', population: '55 M'),
  WorldCountryMeta(iso3: 'LVA', nameFr: 'Lettonie', flag: '🇱🇻', continent: 'Europe', capital: 'Riga', population: '1,9 M'),
  WorldCountryMeta(iso3: 'LBN', nameFr: 'Liban', flag: '🇱🇧', continent: 'Asie', capital: 'Beyrouth', population: '5,4 M'),
  WorldCountryMeta(iso3: 'LTU', nameFr: 'Lituanie', flag: '🇱🇹', continent: 'Europe', capital: 'Vilnius', population: '2,8 M'),
  WorldCountryMeta(iso3: 'LUX', nameFr: 'Luxembourg', flag: '🇱🇺', continent: 'Europe', capital: 'Luxembourg', population: '0,66 M'),
  WorldCountryMeta(iso3: 'MDG', nameFr: 'Madagascar', flag: '🇲🇬', continent: 'Afrique', capital: 'Antananarivo', population: '30 M'),
  WorldCountryMeta(iso3: 'MYS', nameFr: 'Malaisie', flag: '🇲🇾', continent: 'Asie', capital: 'Kuala Lumpur', population: '34 M', aliases: ['Malaysia']),
  WorldCountryMeta(iso3: 'MDV', nameFr: 'Maldives', flag: '🇲🇻', continent: 'Asie', capital: 'Malé', population: '0,5 M'),
  WorldCountryMeta(iso3: 'MLT', nameFr: 'Malte', flag: '🇲🇹', continent: 'Europe', capital: 'La Valette', population: '0,54 M', aliases: ['Malta']),
  WorldCountryMeta(iso3: 'MAR', nameFr: 'Maroc', flag: '🇲🇦', continent: 'Afrique', capital: 'Rabat', population: '37,5 M', aliases: ['Morocco']),
  WorldCountryMeta(iso3: 'MEX', nameFr: 'Mexique', flag: '🇲🇽', continent: 'Amériques', capital: 'Mexico', population: '128 M', aliases: ['Mexico']),
  WorldCountryMeta(iso3: 'MNE', nameFr: 'Monténégro', flag: '🇲🇪', continent: 'Europe', capital: 'Podgorica', population: '0,62 M'),
  WorldCountryMeta(iso3: 'NAM', nameFr: 'Namibie', flag: '🇳🇦', continent: 'Afrique', capital: 'Windhoek', population: '2,6 M'),
  WorldCountryMeta(iso3: 'NPL', nameFr: 'Népal', flag: '🇳🇵', continent: 'Asie', capital: 'Katmandou', population: '30,9 M'),
  WorldCountryMeta(iso3: 'NOR', nameFr: 'Norvège', flag: '🇳🇴', continent: 'Europe', capital: 'Oslo', population: '5,5 M', aliases: ['Norway']),
  WorldCountryMeta(iso3: 'NZL', nameFr: 'Nouvelle-Zélande', flag: '🇳🇿', continent: 'Océanie', capital: 'Wellington', population: '5,2 M', aliases: ['New Zealand']),
  WorldCountryMeta(iso3: 'OMN', nameFr: 'Oman', flag: '🇴🇲', continent: 'Asie', capital: 'Mascate', population: '4,6 M'),
  WorldCountryMeta(iso3: 'UZB', nameFr: 'Ouzbékistan', flag: '🇺🇿', continent: 'Asie', capital: 'Tachkent', population: '36 M'),
  WorldCountryMeta(iso3: 'PAN', nameFr: 'Panama', flag: '🇵🇦', continent: 'Amériques', capital: 'Panama', population: '4,4 M'),
  WorldCountryMeta(iso3: 'PRY', nameFr: 'Paraguay', flag: '🇵🇾', continent: 'Amériques', capital: 'Asuncion', population: '6,8 M'),
  WorldCountryMeta(iso3: 'NLD', nameFr: 'Pays-Bas', flag: '🇳🇱', continent: 'Europe', capital: 'Amsterdam', population: '17,8 M', aliases: ['Netherlands', 'Hollande', 'Amsterdam']),
  WorldCountryMeta(iso3: 'PER', nameFr: 'Pérou', flag: '🇵🇪', continent: 'Amériques', capital: 'Lima', population: '34 M', aliases: ['Peru']),
  WorldCountryMeta(iso3: 'PHL', nameFr: 'Philippines', flag: '🇵🇭', continent: 'Asie', capital: 'Manille', population: '117 M'),
  WorldCountryMeta(iso3: 'POL', nameFr: 'Pologne', flag: '🇵🇱', continent: 'Europe', capital: 'Varsovie', population: '37 M', aliases: ['Poland']),
  WorldCountryMeta(iso3: 'PRT', nameFr: 'Portugal', flag: '🇵🇹', continent: 'Europe', capital: 'Lisbonne', population: '10,4 M', aliases: ['Madère', 'Madere', 'Lisbonne']),
  WorldCountryMeta(iso3: 'QAT', nameFr: 'Qatar', flag: '🇶🇦', continent: 'Asie', capital: 'Doha', population: '2,7 M'),
  WorldCountryMeta(iso3: 'DOM', nameFr: 'République dominicaine', flag: '🇩🇴', continent: 'Amériques', capital: 'Saint-Domingue', population: '11,3 M'),
  WorldCountryMeta(iso3: 'ROU', nameFr: 'Roumanie', flag: '🇷🇴', continent: 'Europe', capital: 'Bucarest', population: '19 M', aliases: ['Romania']),
  WorldCountryMeta(iso3: 'GBR', nameFr: 'Royaume-Uni', flag: '🇬🇧', continent: 'Europe', capital: 'Londres', population: '67,7 M', aliases: ['Angleterre', 'United Kingdom', 'UK', 'Ecosse', 'Londres', 'England']),
  WorldCountryMeta(iso3: 'RUS', nameFr: 'Russie', flag: '🇷🇺', continent: 'Europe', capital: 'Moscou', population: '144 M', aliases: ['Russia']),
  WorldCountryMeta(iso3: 'SEN', nameFr: 'Sénégal', flag: '🇸🇳', continent: 'Afrique', capital: 'Dakar', population: '18 M', aliases: ['Senegal']),
  WorldCountryMeta(iso3: 'SRB', nameFr: 'Serbie', flag: '🇷🇸', continent: 'Europe', capital: 'Belgrade', population: '6,6 M'),
  WorldCountryMeta(iso3: 'SYC', nameFr: 'Seychelles', flag: '🇸🇨', continent: 'Afrique', capital: 'Victoria', population: '0,1 M'),
  WorldCountryMeta(iso3: 'SGP', nameFr: 'Singapour', flag: '🇸🇬', continent: 'Asie', capital: 'Singapour', population: '5,9 M', aliases: ['Singapore']),
  WorldCountryMeta(iso3: 'SVK', nameFr: 'Slovaquie', flag: '🇸🇰', continent: 'Europe', capital: 'Bratislava', population: '5,4 M'),
  WorldCountryMeta(iso3: 'SVN', nameFr: 'Slovénie', flag: '🇸🇮', continent: 'Europe', capital: 'Ljubljana', population: '2,1 M'),
  WorldCountryMeta(iso3: 'LKA', nameFr: 'Sri Lanka', flag: '🇱🇰', continent: 'Asie', capital: 'Sri Jayawardenapura', population: '22 M'),
  WorldCountryMeta(iso3: 'SWE', nameFr: 'Suède', flag: '🇸🇪', continent: 'Europe', capital: 'Stockholm', population: '10,5 M', aliases: ['Sweden']),
  WorldCountryMeta(iso3: 'CHE', nameFr: 'Suisse', flag: '🇨🇭', continent: 'Europe', capital: 'Berne', population: '8,9 M', aliases: ['Switzerland']),
  WorldCountryMeta(iso3: 'TZA', nameFr: 'Tanzanie', flag: '🇹🇿', continent: 'Afrique', capital: 'Dodoma', population: '67 M', aliases: ['Zanzibar']),
  WorldCountryMeta(iso3: 'CZE', nameFr: 'Tchéquie', flag: '🇨🇿', continent: 'Europe', capital: 'Prague', population: '10,8 M', aliases: ['Prague', 'Czechia']),
  WorldCountryMeta(iso3: 'THA', nameFr: 'Thaïlande', flag: '🇹🇭', continent: 'Asie', capital: 'Bangkok', population: '71,8 M', aliases: ['Thailand']),
  WorldCountryMeta(iso3: 'TUN', nameFr: 'Tunisie', flag: '🇹🇳', continent: 'Afrique', capital: 'Tunis', population: '12,4 M', aliases: ['Tunisia', 'Djerba']),
  WorldCountryMeta(iso3: 'TUR', nameFr: 'Turquie', flag: '🇹🇷', continent: 'Asie', capital: 'Ankara', population: '85 M', aliases: ['Turkey']),
  WorldCountryMeta(iso3: 'UKR', nameFr: 'Ukraine', flag: '🇺🇦', continent: 'Europe', capital: 'Kiev', population: '37 M'),
  WorldCountryMeta(iso3: 'URY', nameFr: 'Uruguay', flag: '🇺🇾', continent: 'Amériques', capital: 'Montevideo', population: '3,4 M'),
  WorldCountryMeta(iso3: 'VNM', nameFr: 'Viêt Nam', flag: '🇻🇳', continent: 'Asie', capital: 'Hanoï', population: '99 M', aliases: ['Vietnam', 'Viet Nam']),
];

String normalizeCountryKey(String input) {
  const from = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿÀÁÂÃÄÅÇÈÉÊËÌÍÎÏÑÒÓÔÕÖÙÚÛÜÝŸ';
  const to = 'aaaaaaceeeeiiiinooooouuuuyyAAAAAACEEEEIIIINOOOOOUUUUYY';
  var s = input.trim().toLowerCase();
  for (var i = 0; i < from.length; i++) {
    s = s.replaceAll(from[i], to[i].toLowerCase());
  }
  return s.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

final Map<String, WorldCountryMeta> kCountriesByIso = {
  for (final c in kWorldCountries) c.iso3: c,
};

WorldCountryMeta? matchCountryMeta(String rawName) {
  final norm = normalizeCountryKey(rawName);
  if (norm.isEmpty) return null;

  for (final c in kWorldCountries) {
    if (normalizeCountryKey(c.nameFr) == norm) return c;
    for (final a in c.aliases) {
      if (normalizeCountryKey(a) == norm) return c;
    }
  }
  final firstSegment = normalizeCountryKey(rawName.split(RegExp(r'[-–—(:]')).first);
  if (firstSegment.isNotEmpty) {
    for (final c in kWorldCountries) {
      if (normalizeCountryKey(c.nameFr) == firstSegment) return c;
      for (final a in c.aliases) {
        if (normalizeCountryKey(a) == firstSegment) return c;
      }
    }
  }
  for (final c in kWorldCountries) {
    final cNorm = normalizeCountryKey(c.nameFr);
    if (cNorm.length >= 4 && norm.contains(cNorm)) return c;
    for (final a in c.aliases) {
      final aNorm = normalizeCountryKey(a);
      if (aNorm.length >= 4 && norm.contains(aNorm)) return c;
    }
  }
  return null;
}

class _CountryGeoShape {
  final String iso3;
  final String name;
  final LatLng centerLatLng;
  final List<List<LatLng>> polygonsLatLng;

  const _CountryGeoShape({
    required this.iso3,
    required this.name,
    required this.centerLatLng,
    required this.polygonsLatLng,
  });
}

class WorldMapTab extends StatefulWidget {
  final List<CountryVisitStats> visitedCountries;
  final List<MapGeoPhoto> geoPhotos;
  final List<String> availableYears;
  final String? selectedYear;
  final void Function(String? year)? onYearChanged;
  final List<WonderAlbumOption> wonderAlbums;
  final Map<String, WonderUserState>? wonderStates;
  final List<WonderPhotoPreview> Function(List<String> albumIds, List<int> assignedPhotoIds, WorldWonder wonder)? onFetchWonderPhotos;
  final int totalPhotos;
  final int totalVideos;
  final bool isVideoMode;
  final VoidCallback onAddCountryFolder;
  final void Function(String albumId) onOpenAlbum;
  final void Function(CountryVisitStats stats) onOpenCountryMedia;
  final void Function(CountryVisitStats stats)? onDeleteCountry;
  final VoidCallback? onWonderStatesChanged;
  final List<FranceFolderOption> franceFolders;
  final FranceZoneMediaCounts Function(List<String> albumIds, FranceZoneGeo zone)? onResolveFranceZoneCounts;
  final void Function(String title, List<String> albumIds, FranceZoneGeo zone)? onOpenFranceZoneMedia;
  final void Function(String albumId)? onOpenFranceFolder;

  const WorldMapTab({
    super.key,
    required this.visitedCountries,
    this.geoPhotos = const [],
    this.availableYears = const [],
    this.selectedYear,
    this.onYearChanged,
    this.wonderAlbums = const [],
    this.wonderStates,
    this.onFetchWonderPhotos,
    required this.totalPhotos,
    required this.totalVideos,
    this.isVideoMode = false,
    required this.onAddCountryFolder,
    required this.onOpenAlbum,
    required this.onOpenCountryMedia,
    this.onDeleteCountry,
    this.onWonderStatesChanged,
    this.franceFolders = const [],
    this.onResolveFranceZoneCounts,
    this.onOpenFranceZoneMedia,
    this.onOpenFranceFolder,
  });

  @override
  State<WorldMapTab> createState() => _WorldMapTabState();
}

class _WorldMapTabState extends State<WorldMapTab> {
  static List<_CountryGeoShape>? _cachedShapes;
  List<_CountryGeoShape>? _shapes;
  final MapController _mapController = MapController();
  double _currentZoom = 2.2;
  LatLng _currentCenter = const LatLng(22.0, 12.0);
  String _wonderFilter = 'none'; // 'none', 'all', 'modern', 'nature', 'ancient', 'visited'
  Map<String, WonderUserState> _wonderStates = {};
  List<TravelJournalEntry> _journalEntries = [];
  List<FranceZoneGeo>? _franceRegions;
  List<FranceZoneGeo>? _franceDepartments;
  Map<String, List<String>> _franceAssignments = {};
  String? _selectedFranceRegionCode;
  bool _loadingFranceData = false;
  String? _highlightedIso;
  bool _showListMode = false;
  bool _isSatellite = true;
  final bool _showRoutes = false;

  bool get _isWondersMode => _wonderFilter != 'none';
  bool get _isViewportOverFrance =>
      _currentCenter.latitude >= 41.0 &&
      _currentCenter.latitude <= 51.6 &&
      _currentCenter.longitude >= -5.6 &&
      _currentCenter.longitude <= 10.2;
  bool get _isFranceMode => !_isWondersMode && _currentZoom >= 5.2 && _isViewportOverFrance;
  bool get _isFranceDepartmentLevel => _currentZoom >= 6.8 || _selectedFranceRegionCode != null;

  @override
  void initState() {
    super.initState();
    _loadGeoJson();
    _loadWonderStates();
    _loadJournalEntries();
    _loadFranceData();
  }

  Future<void> _loadFranceData() async {
    if (_loadingFranceData) return;
    if (_franceRegions != null && _franceDepartments != null) return;
    _loadingFranceData = true;
    try {
      final results = await Future.wait([
        FranceGeoLoader.loadRegions(),
        FranceGeoLoader.loadDepartments(),
        FranceAssignmentsStorage.load(),
      ]);
      if (!mounted) return;
      setState(() {
        _franceRegions = results[0] as List<FranceZoneGeo>;
        _franceDepartments = results[1] as List<FranceZoneGeo>;
        _franceAssignments = results[2] as Map<String, List<String>>;
      });
    } catch (_) {
    } finally {
      _loadingFranceData = false;
    }
  }

  void _enterFranceMode() {
    _loadFranceData();
    const franceCenter = LatLng(46.6, 2.5);
    setState(() {
      _wonderFilter = 'none';
      _selectedFranceRegionCode = null;
      _showListMode = false;
      _currentCenter = franceCenter;
      _currentZoom = 5.6;
    });
    _mapController.move(franceCenter, 5.6);
  }

  ({List<FranceZoneStats> regions, List<FranceZoneStats> departments}) _evaluateFranceZones() {
    final regions = _franceRegions ?? const <FranceZoneGeo>[];
    final departments = _franceDepartments ?? const <FranceZoneGeo>[];
    final foldersById = {for (final f in widget.franceFolders) f.id: f};
    final regionNameByCode = {for (final r in regions) r.code: r.name};

    final deptStatsList = <FranceZoneStats>[];
    final deptsByRegionCode = <String, List<FranceZoneStats>>{};

    for (final d in departments) {
      final assignedIds = _franceAssignments[d.id] ?? const <String>[];
      final directFolders = assignedIds.map((id) => foldersById[id]).whereType<FranceFolderOption>().toList();
      final counts = widget.onResolveFranceZoneCounts != null
          ? widget.onResolveFranceZoneCounts!(assignedIds, d)
          : const FranceZoneMediaCounts();
      final stat = FranceZoneStats(
        zone: d,
        parentRegionName: d.regionCode != null ? regionNameByCode[d.regionCode] : null,
        directFolders: directFolders,
        allFolders: directFolders,
        photoCount: counts.photoCount,
        videoCount: counts.videoCount,
        gpsCount: counts.gpsCount,
      );
      deptStatsList.add(stat);
      if (d.regionCode != null) {
        deptsByRegionCode.putIfAbsent(d.regionCode!, () => []).add(stat);
      }
    }

    final regionStatsList = <FranceZoneStats>[];
    for (final r in regions) {
      final childDepts = deptsByRegionCode[r.code] ?? const <FranceZoneStats>[];
      final directIds = _franceAssignments[r.id] ?? const <String>[];
      final directFolders = directIds.map((id) => foldersById[id]).whereType<FranceFolderOption>().toList();
      final combinedIds = <String>{
        ...directIds,
        for (final d in childDepts) ...(_franceAssignments[d.zone.id] ?? const <String>[]),
      }.toList();
      final allFolders = combinedIds.map((id) => foldersById[id]).whereType<FranceFolderOption>().toList();
      final counts = widget.onResolveFranceZoneCounts != null
          ? widget.onResolveFranceZoneCounts!(combinedIds, r)
          : const FranceZoneMediaCounts();
      regionStatsList.add(
        FranceZoneStats(
          zone: r,
          directFolders: directFolders,
          allFolders: allFolders,
          photoCount: counts.photoCount,
          videoCount: counts.videoCount,
          gpsCount: counts.gpsCount,
          childDepartments: childDepts,
        ),
      );
    }

    return (regions: regionStatsList, departments: deptStatsList);
  }

  Future<void> _toggleFranceFolderAssignment(String zoneId, String albumId) async {
    final next = <String, List<String>>{
      for (final e in _franceAssignments.entries) e.key: List<String>.from(e.value),
    };
    final list = next.putIfAbsent(zoneId, () => []);
    if (list.contains(albumId)) {
      list.remove(albumId);
    } else {
      list.add(albumId);
    }
    if (list.isEmpty) {
      next.remove(zoneId);
    }
    setState(() => _franceAssignments = next);
    await FranceAssignmentsStorage.save(next);
  }

  void _openFranceZoneDetails(FranceZoneStats initialStats) {
    final isCompact = MediaQuery.of(context).size.width < 700;
    final zoneId = initialStats.zone.id;

    FranceZoneStats resolveLatest() {
      final evaluated = _evaluateFranceZones();
      final pool = initialStats.zone.kind == FranceZoneKind.region
          ? evaluated.regions
          : evaluated.departments;
      return pool.firstWhere(
        (s) => s.zone.id == zoneId,
        orElse: () => initialStats,
      );
    }

    Widget buildSheet(BuildContext sheetCtx, ScrollController scrollCtrl, void Function(VoidCallback) setSheetState) {
      final current = resolveLatest();
      final allAssignedIds = current.allFolders.map((f) => f.id).toList();
      return FranceZoneDetailSheet(
        stats: current,
        availableFolders: widget.franceFolders,
        scrollController: scrollCtrl,
        onToggleFolder: (albumId) async {
          await _toggleFranceFolderAssignment(zoneId, albumId);
          if (sheetCtx.mounted) setSheetState(() {});
        },
        onOpenFolder: (albumId) {
          Navigator.of(sheetCtx).pop();
          if (widget.onOpenFranceFolder != null) {
            widget.onOpenFranceFolder!(albumId);
          } else {
            widget.onOpenAlbum(albumId);
          }
        },
        onOpenAllMedia: widget.onOpenFranceZoneMedia == null
            ? null
            : () {
                Navigator.of(sheetCtx).pop();
                widget.onOpenFranceZoneMedia!(
                  '🇫🇷 ${current.zone.displayLabel}',
                  allAssignedIds,
                  current.zone,
                );
              },
        onZoomToDepartments: current.zone.kind == FranceZoneKind.region
            ? () {
                Navigator.of(sheetCtx).pop();
                setState(() {
                  _selectedFranceRegionCode = current.zone.code;
                  _currentZoom = 7.6;
                });
                if (!_showListMode) {
                  _mapController.move(current.zone.center, 7.6);
                }
              }
            : null,
        onSelectDepartment: (dept) {
          Navigator.of(sheetCtx).pop();
          if (!_showListMode) {
            setState(() {
              _selectedFranceRegionCode = dept.zone.regionCode;
              _currentZoom = 8.4;
            });
            _mapController.move(dept.zone.center, 8.4);
          }
          _openFranceZoneDetails(dept);
        },
        onClose: () => Navigator.of(sheetCtx).pop(),
      );
    }

    if (isCompact) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.45,
          maxChildSize: 0.94,
          expand: false,
          builder: (_, scrollCtrl) => StatefulBuilder(
            builder: (sheetCtx, setSheetState) => buildSheet(sheetCtx, scrollCtrl, setSheetState),
          ),
        ),
      );
    } else {
      showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540, maxHeight: 680),
            child: StatefulBuilder(
              builder: (sheetCtx, setSheetState) => buildSheet(sheetCtx, ScrollController(), setSheetState),
            ),
          ),
        ),
      );
    }
  }

  Future<void> _loadJournalEntries() async {
    final entries = await TravelJournalStorage.load();
    if (mounted) setState(() => _journalEntries = entries);
  }

  Future<void> _openJournalEditor({
    required String countryIso,
    required String countryName,
    required String countryFlag,
    List<JournalAlbumRef> countryAlbums = const [],
    TravelJournalEntry? existing,
  }) async {
    final result = await showDialog<TravelJournalEntry>(
      context: context,
      builder: (_) => TravelJournalEditorDialog(
        countryIso: countryIso,
        countryName: countryName,
        countryFlag: countryFlag,
        countryAlbums: countryAlbums,
        existing: existing,
      ),
    );
    if (result == null) return;
    setState(() {
      final idx = _journalEntries.indexWhere((e) => e.id == result.id);
      if (idx >= 0) {
        _journalEntries[idx] = result;
      } else {
        _journalEntries.insert(0, result);
      }
      _journalEntries.sort((a, b) => b.createdAtMs.compareTo(a.createdAtMs));
    });
    await TravelJournalStorage.save(_journalEntries);
  }

  void _openJournalTimeline() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StatefulBuilder(
          builder: (ctx, setPageState) => TravelJournalTimelineSheet(
            entries: _journalEntries,
            onOpenAlbum: widget.onOpenAlbum,
            onFocusCountry: (iso) {
              final match = widget.visitedCountries.where((c) => c.meta.iso3 == iso).firstOrNull;
              if (match != null) {
                final shape = _shapes?.where((s) => s.iso3 == iso).firstOrNull;
                if (shape != null) _mapController.move(shape.centerLatLng, 4.5);
                _openCountryDetails(match);
              }
            },
            onEditEntry: (entry) async {
              final match = widget.visitedCountries.where((c) => c.meta.iso3 == entry.countryIso).firstOrNull;
              final albums = match?.albums
                      .map((a) => JournalAlbumRef(
                            id: a.albumId,
                            name: a.name,
                            coverThumbUrl: a.coverThumbUrl,
                            dateRange: a.dateRange ?? a.dateHint,
                          ))
                      .toList() ??
                  const <JournalAlbumRef>[];
              await _openJournalEditor(
                countryIso: entry.countryIso,
                countryName: entry.countryName,
                countryFlag: entry.countryFlag,
                countryAlbums: albums,
                existing: entry,
              );
              setPageState(() {});
            },
            onDeleteEntry: (id) async {
              setState(() => _journalEntries.removeWhere((e) => e.id == id));
              await TravelJournalStorage.save(_journalEntries);
              setPageState(() {});
            },
            onAddNewEntry: () async {
              final firstCountry = widget.visitedCountries.isNotEmpty
                  ? widget.visitedCountries.first
                  : null;
              await _openJournalEditor(
                countryIso: firstCountry?.meta.iso3 ?? 'FRA',
                countryName: firstCountry?.meta.nameFr ?? 'France',
                countryFlag: firstCountry?.meta.flag ?? '🇫🇷',
                countryAlbums: firstCountry?.albums
                        .map((a) => JournalAlbumRef(
                              id: a.albumId,
                              name: a.name,
                              coverThumbUrl: a.coverThumbUrl,
                              dateRange: a.dateRange ?? a.dateHint,
                            ))
                        .toList() ??
                    const [],
              );
              setPageState(() {});
            },
          ),
        ),
      ),
    );
  }

  Map<String, WonderUserState> get _effectiveWonderStates =>
      widget.wonderStates ?? _wonderStates;

  Future<void> _loadWonderStates() async {
    final loaded = await WondersStorage.load();
    if (mounted) setState(() => _wonderStates = loaded);
  }

  List<WonderEvaluation> _evaluateWonders({Map<String, WonderUserState>? statesOverride}) {
    final albumsById = {for (final a in widget.wonderAlbums) a.id: a};
    final states = statesOverride ?? _effectiveWonderStates;
    return kWorldWonders.map((w) {
      final userState = states[w.id];
      final assignedPhotoIds = userState?.assignedPhotoIds ?? const <int>[];
      final hasAssignedPhotos = assignedPhotoIds.isNotEmpty;
      String? linkedId = userState?.assignedAlbumId;
      String? linkedName = linkedId != null ? albumsById[linkedId]?.name : null;

      // Auto-match album by whole-word keyword if none manually assigned and not explicitly unlinked
      if (linkedId == null && !(userState?.albumUnlinked ?? false)) {
        for (final alb in widget.wonderAlbums) {
          if (wonderMatchesAlbumName(w, alb.name)) {
            linkedId = alb.id;
            linkedName = alb.name;
            break;
          }
        }
      }

      // Check GPS proximity (~25 km)
      final hasGpsMatch = widget.geoPhotos.any(
        (p) => haversineKm(p.latitude, p.longitude, w.lat, w.lon) <= 25.0,
      );

      String? source;
      bool visited = false;
      if (userState?.manualVisited == true) {
        visited = true;
        source = userState?.assignedAlbumId != null
            ? 'Album'
            : (hasAssignedPhotos ? 'Photos' : 'Manuel');
      } else if (hasAssignedPhotos && userState?.manualVisited != false) {
        visited = true;
        source = 'Photos';
      } else if (hasGpsMatch) {
        visited = true;
        source = 'GPS';
      } else if (linkedId != null && userState?.manualVisited != false) {
        visited = true;
        source = 'Album';
      }

      final photos = widget.onFetchWonderPhotos != null
          ? widget.onFetchWonderPhotos!(
              linkedId != null ? [linkedId] : const [],
              assignedPhotoIds,
              w,
            )
          : const <WonderPhotoPreview>[];

      return WonderEvaluation(
        wonder: w,
        isVisited: visited,
        validationSource: source,
        linkedAlbumId: linkedId,
        linkedAlbumName: linkedName,
        assignedPhotoIds: assignedPhotoIds,
        photos: photos,
        coverPhotoId: userState?.coverPhotoId,
        useDefaultCover: userState?.useDefaultCover ?? false,
      );
    }).toList();
  }

  void _openWonderDetails(WonderEvaluation eval) {
    _mapController.move(LatLng(eval.wonder.lat, eval.wonder.lon), math.max(_currentZoom, 5.0));
    final isCompact = MediaQuery.of(context).size.width < 700;
    WonderEvaluation currentEval = eval;

    void handleUpdate(WonderUserState nextState, StateSetter setSheetState) {
      final updated = Map<String, WonderUserState>.from(_effectiveWonderStates);
      updated[eval.wonder.id] = nextState;
      setState(() => _wonderStates = updated);
      final refreshedList = _evaluateWonders(statesOverride: updated);
      final refreshed = refreshedList.firstWhere(
        (e) => e.wonder.id == eval.wonder.id,
        orElse: () => currentEval,
      );
      setSheetState(() => currentEval = refreshed);
      WondersStorage.save(updated).then((_) {
        widget.onWonderStatesChanged?.call();
      });
    }

    if (isCompact) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheetState) => DraggableScrollableSheet(
            initialChildSize: 0.82,
            minChildSize: 0.45,
            maxChildSize: 0.94,
            expand: false,
            builder: (_, scrollCtrl) => WonderDetailSheet(
              evaluation: currentEval,
              availableAlbums: widget.wonderAlbums,
              scrollController: scrollCtrl,
              onUpdateState: (s) => handleUpdate(s, setSheetState),
              onOpenAlbum: (id) {
                Navigator.of(ctx).pop();
                widget.onOpenAlbum(id);
              },
              onClose: () => Navigator.of(ctx).pop(),
            ),
          ),
        ),
      );
    } else {
      final desktopScrollCtrl = ScrollController();
      showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheetState) => Dialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
              child: WonderDetailSheet(
                evaluation: currentEval,
                availableAlbums: widget.wonderAlbums,
                scrollController: desktopScrollCtrl,
                onUpdateState: (s) => handleUpdate(s, setSheetState),
                onOpenAlbum: (id) {
                  Navigator.of(ctx).pop();
                  widget.onOpenAlbum(id);
                },
                onClose: () => Navigator.of(ctx).pop(),
              ),
            ),
          ),
        ),
      ).whenComplete(desktopScrollCtrl.dispose);
    }
  }

  Future<void> _loadGeoJson() async {
    if (_cachedShapes != null) {
      setState(() => _shapes = _cachedShapes);
      return;
    }
    try {
      final raw = await rootBundle.loadString('assets/data/world_countries.json');
      final list = jsonDecode(raw) as List<dynamic>;
      final parsed = <_CountryGeoShape>[];
      for (final item in list) {
        final m = item as Map<String, dynamic>;
        final iso = m['id'] as String;
        final name = m['name'] as String;
        final center = m['center'] as List<dynamic>;
        final polysRaw = m['polygons'] as List<dynamic>;
        final polys = <List<LatLng>>[];
        for (final pr in polysRaw) {
          final pts = (pr as List<dynamic>)
              .map((pt) => LatLng(
                    (pt[1] as num).toDouble().clamp(-85.0, 85.0),
                    (pt[0] as num).toDouble().clamp(-180.0, 180.0),
                  ))
              .toList();
          if (pts.length >= 3) polys.add(pts);
        }
        if (polys.isEmpty) continue;
        parsed.add(_CountryGeoShape(
          iso3: iso,
          name: name,
          centerLatLng: LatLng(
            (center[1] as num).toDouble().clamp(-85.0, 85.0),
            (center[0] as num).toDouble().clamp(-180.0, 180.0),
          ),
          polygonsLatLng: polys,
        ));
      }
      _cachedShapes = parsed;
      if (mounted) setState(() => _shapes = parsed);
    } catch (_) {}
  }

  void _focusContinent(String continent) {
    if (_showListMode) return;
    final LatLng target;
    final double zoom;
    switch (continent) {
      case 'Europe':
        target = const LatLng(48.0, 12.0);
        zoom = 4.0;
        break;
      case 'Afrique':
        target = const LatLng(6.0, 18.0);
        zoom = 3.2;
        break;
      case 'Amériques':
        target = const LatLng(12.0, -72.0);
        zoom = 2.7;
        break;
      case 'Asie':
        target = const LatLng(30.0, 88.0);
        zoom = 3.2;
        break;
      case 'Océanie':
        target = const LatLng(-24.0, 138.0);
        zoom = 3.6;
        break;
      default:
        target = const LatLng(22.0, 12.0);
        zoom = 2.2;
    }
    _mapController.move(target, zoom);
  }

  void _stepZoom(double delta) {
    final nextZoom = (_currentZoom + delta).clamp(1.5, 16.0);
    _mapController.move(_mapController.camera.center, nextZoom);
  }

  bool _pointInPolygonLatLng(LatLng p, List<LatLng> poly) {
    var inside = false;
    for (int i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      final xi = poly[i].longitude, yi = poly[i].latitude;
      final xj = poly[j].longitude, yj = poly[j].latitude;
      final intersect = ((yi > p.latitude) != (yj > p.latitude)) &&
          (p.longitude <
              (xj - xi) * (p.latitude - yi) / ((yj - yi) == 0 ? 1e-9 : (yj - yi)) + xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }

  void _handleMapTapLatLng(LatLng point, Map<String, CountryVisitStats> visitedByIso) {
    if (_isFranceMode && _franceRegions != null && _franceDepartments != null) {
      final evaluated = _evaluateFranceZones();
      if (_isFranceDepartmentLevel) {
        final orderedDepts = _selectedFranceRegionCode == null
            ? evaluated.departments
            : [
                ...evaluated.departments.where((d) => d.zone.regionCode == _selectedFranceRegionCode),
                ...evaluated.departments.where((d) => d.zone.regionCode != _selectedFranceRegionCode),
              ];
        for (final dept in orderedDepts) {
          if (dept.zone.containsPoint(point.latitude, point.longitude)) {
            _openFranceZoneDetails(dept);
            return;
          }
        }
      } else {
        for (final reg in evaluated.regions) {
          if (reg.zone.containsPoint(point.latitude, point.longitude)) {
            _openFranceZoneDetails(reg);
            return;
          }
        }
      }
      // Si l'utilisateur clique sur un pays voisin (Italie, Espagne, Suisse...), on continue normalement
    }

    final shapes = _shapes;
    if (shapes == null) return;

    for (final s in shapes) {
      if (!visitedByIso.containsKey(s.iso3)) continue;
      for (final poly in s.polygonsLatLng) {
        if (_pointInPolygonLatLng(point, poly)) {
          _openCountryDetails(visitedByIso[s.iso3]!);
          return;
        }
      }
    }

    for (final s in shapes) {
      for (final poly in s.polygonsLatLng) {
        if (_pointInPolygonLatLng(point, poly)) {
          final meta = kCountriesByIso[s.iso3];
          final label = meta != null ? '${meta.flag} ${meta.nameFr}' : s.name;
          setState(() => _highlightedIso = s.iso3);
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFF1E293B),
              behavior: SnackBarBehavior.floating,
              content: Text(
                '$label — aucun album ou média pour le moment',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              action: SnackBarAction(
                label: 'Ajouter',
                textColor: const Color(0xFFF97316),
                onPressed: widget.onAddCountryFolder,
              ),
              duration: const Duration(seconds: 3),
            ),
          );
          return;
        }
      }
    }
  }

  void _openCountryDetails(CountryVisitStats stats) {
    setState(() => _highlightedIso = stats.meta.iso3);
    final isCompact = MediaQuery.of(context).size.width < 700;
    if (isCompact) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: const Color(0xFFFFFFFF),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => DraggableScrollableSheet(
          initialChildSize: 0.72,
          minChildSize: 0.42,
          maxChildSize: 0.94,
          expand: false,
          builder: (_, scrollCtrl) => _CountryDetailSheet(
            stats: stats,
            journalEntries: _journalEntries.where((e) => e.countryIso == stats.meta.iso3).toList(),
            onAddJournalEntry: () {
              Navigator.of(ctx).pop();
              _openJournalEditor(
                countryIso: stats.meta.iso3,
                countryName: stats.meta.nameFr,
                countryFlag: stats.meta.flag,
                countryAlbums: stats.albums
                    .map((a) => JournalAlbumRef(
                          id: a.albumId,
                          name: a.name,
                          coverThumbUrl: a.coverThumbUrl,
                          dateRange: a.dateRange ?? a.dateHint,
                        ))
                    .toList(),
              );
            },
            scrollController: scrollCtrl,
            onOpenAlbum: (id) {
              Navigator.of(ctx).pop();
              widget.onOpenAlbum(id);
            },
            onOpenCountryMedia: () {
              Navigator.of(ctx).pop();
              widget.onOpenCountryMedia(stats);
            },
            onDeleteCountry: widget.onDeleteCountry == null
                ? null
                : () {
                    Navigator.of(ctx).pop();
                    widget.onDeleteCountry!(stats);
                  },
            onExploreFranceRegions: stats.meta.iso3 == 'FRA'
                ? () {
                    Navigator.of(ctx).pop();
                    _enterFranceMode();
                  }
                : null,
            onClose: () => Navigator.of(ctx).pop(),
          ),
        ),
      );
    } else {
      showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: const Color(0xFFFFFFFF),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFEBDDC6)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540, maxHeight: 680),
            child: _CountryDetailSheet(
              stats: stats,
              journalEntries: _journalEntries.where((e) => e.countryIso == stats.meta.iso3).toList(),
              onAddJournalEntry: () {
                Navigator.of(ctx).pop();
                _openJournalEditor(
                  countryIso: stats.meta.iso3,
                  countryName: stats.meta.nameFr,
                  countryFlag: stats.meta.flag,
                  countryAlbums: stats.albums
                      .map((a) => JournalAlbumRef(
                            id: a.albumId,
                            name: a.name,
                            coverThumbUrl: a.coverThumbUrl,
                            dateRange: a.dateRange ?? a.dateHint,
                          ))
                      .toList(),
                );
              },
              scrollController: ScrollController(),
              onOpenAlbum: (id) {
                Navigator.of(ctx).pop();
                widget.onOpenAlbum(id);
              },
              onOpenCountryMedia: () {
                Navigator.of(ctx).pop();
                widget.onOpenCountryMedia(stats);
              },
              onDeleteCountry: widget.onDeleteCountry == null
                  ? null
                  : () {
                      Navigator.of(ctx).pop();
                      widget.onDeleteCountry!(stats);
                    },
              onExploreFranceRegions: stats.meta.iso3 == 'FRA'
                  ? () {
                      Navigator.of(ctx).pop();
                      _enterFranceMode();
                    }
                  : null,
              onClose: () => Navigator.of(ctx).pop(),
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final visitedByIso = {
      for (final c in widget.visitedCountries) c.meta.iso3: c,
    };
    final allWonders = _evaluateWonders();
    final visitedWondersCount = allWonders.where((e) => e.isVisited).length;
    final filteredWonders = switch (_wonderFilter) {
      'modern' => allWonders.where((e) => e.wonder.category == WonderCategory.modern).toList(),
      'nature' => allWonders.where((e) => e.wonder.category == WonderCategory.nature).toList(),
      'ancient' => allWonders.where((e) => e.wonder.category == WonderCategory.ancient).toList(),
      'visited' => allWonders.where((e) => e.isVisited).toList(),
      _ => allWonders,
    };
    final isCompact = MediaQuery.of(context).size.width < 700;

    return Column(
      children: [
        Container(
          padding: EdgeInsets.fromLTRB(isCompact ? 10 : 20, 8, isCompact ? 10 : 20, 8),
          decoration: const BoxDecoration(
            color: Color(0xFFFFF7E8),
            border: Border(bottom: BorderSide(color: Color(0xFFF1E6D2))),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _summaryPill(
                            Icons.public_rounded,
                            '${widget.visitedCountries.length} pays',
                            const Color(0xFFF97316),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: _openJournalTimeline,
                            child: _summaryPill(
                              Icons.menu_book_rounded,
                              '${_journalEntries.length} récit${_journalEntries.length > 1 ? 's' : ''}',
                              const Color(0xFF0E7490),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (!widget.isVideoMode)
                            _summaryPill(
                              Icons.photo_outlined,
                              '${widget.totalPhotos}',
                              const Color(0xFF0284C7),
                            ),
                          if (widget.isVideoMode)
                            _summaryPill(
                              Icons.videocam_outlined,
                              '${widget.totalVideos}',
                              const Color(0xFF8B5CF6),
                            ),
                          if (widget.geoPhotos.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            _summaryPill(
                              Icons.gps_fixed_rounded,
                              '${widget.geoPhotos.length} GPS',
                              const Color(0xFF10B981),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Tooltip(
                    message: _showListMode ? 'Afficher la carte' : 'Afficher la liste',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _showListMode = !_showListMode),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6EFE2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFEBDDC6)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _showListMode ? Icons.map_outlined : Icons.format_list_bulleted_rounded,
                              size: 16,
                              color: const Color(0xFF1E293B),
                            ),
                            if (!isCompact) ...[
                              const SizedBox(width: 6),
                              Text(
                                _showListMode ? 'Carte' : 'Liste',
                                style: const TextStyle(fontSize: 12, color: Color(0xFF1E293B)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0EA5E9),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(horizontal: isCompact ? 10 : 12, vertical: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: widget.onAddCountryFolder,
                    icon: const Icon(Icons.add_location_alt_outlined, size: 16),
                    label: Text(
                      isCompact ? 'Pays' : 'Ajouter un pays',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ('none', '🌍 Carte Pays'),
                    ('all', '🏛️ Merveilles (${allWonders.length})'),
                    ('modern', '✨ Nouvelles (7)'),
                    ('nature', '🌿 Nature (7)'),
                    ('ancient', '🏺 Antiques (7)'),
                    ('visited', '✅ Visitées ($visitedWondersCount)'),
                  ].map((item) {
                    final key = item.$1;
                    final label = item.$2;
                    final selected = _wonderFilter == key;
                    final chipColor = key == 'nature'
                        ? const Color(0xFF059669)
                        : (key == 'none' ? const Color(0xFFF97316) : const Color(0xFFD97706));
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: selected,
                        onSelected: (_) {
                          setState(() {
                            _wonderFilter = key;
                            _selectedFranceRegionCode = null;
                          });
                          if (key != 'none' && !_showListMode) {
                            _mapController.move(const LatLng(22.0, 12.0), 2.0);
                          }
                        },
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? Colors.white : const Color(0xFF475569),
                        ),
                        backgroundColor: const Color(0xFFF6EFE2),
                        selectedColor: chipColor,
                        side: BorderSide(
                          color: selected ? chipColor : const Color(0xFFEBDDC6),
                        ),
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _showListMode
              ? (_isFranceMode
                  ? _buildFranceListView()
                  : (_isWondersMode
                      ? _buildWondersListView(filteredWonders)
                      : _buildCountryListView(widget.visitedCountries)))
              : _buildInteractiveMap(
                  visitedByIso,
                  widget.visitedCountries,
                  filteredWonders,
                  isCompact,
                ),
        ),
      ],
    );
  }

  Widget _summaryPill(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildCountryListView(List<CountryVisitStats> countries) {
    if (countries.isEmpty) {
      return const Center(
        child: Text(
          'Aucun pays visité dans cette région.',
          style: TextStyle(color: Color(0xFF64748B)),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: countries.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final c = countries[idx];
        return Material(
          color: const Color(0xFFFFFFFF),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _openCountryDetails(c),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFF97316).withOpacity(0.25)),
              ),
              child: Row(
                children: [
                  Text(c.meta.flag, style: const TextStyle(fontSize: 28)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.meta.nameFr,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${c.meta.capital} · ${c.albums.length} album${c.albums.length > 1 ? 's' : ''}',
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${c.photoCount} photos',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFF97316),
                        ),
                      ),
                      if (c.videoCount > 0)
                        Text(
                          '${c.videoCount} vidéos',
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFFA78BFA)),
                        ),
                    ],
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWondersListView(List<WonderEvaluation> wonders) {
    if (wonders.isEmpty) {
      return const Center(
        child: Text(
          'Aucune merveille dans cette catégorie.',
          style: TextStyle(color: Color(0xFF64748B)),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: wonders.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final eval = wonders[idx];
        final w = eval.wonder;
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _openWonderDetails(eval),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: eval.isVisited
                      ? const Color(0xFF10B981).withValues(alpha: 0.45)
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: WonderCoverImage(
                        wonder: w,
                        userPhotoUrl: eval.resolvedCoverThumbUrl,
                        fallbackFlagSize: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${w.flag} ${w.name}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E293B),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(
                              eval.isVisited ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                              size: 18,
                              color: eval.isVisited ? const Color(0xFF10B981) : const Color(0xFF94A3B8),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${w.locationName} · ${w.era}',
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          eval.isVisited
                              ? 'Visitée (${eval.validationSource})${eval.photos.isNotEmpty ? ' · ${eval.photos.length} photos' : ''}'
                              : switch (w.category) {
                                  WonderCategory.modern => 'Merveille Moderne',
                                  WonderCategory.nature => '🌿 Merveille de la Nature',
                                  WonderCategory.ancient => 'Merveille Antique',
                                },
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: eval.isVisited ? const Color(0xFF059669) : const Color(0xFFD97706),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildYearSliderBar() {
    final years = widget.availableYears;
    if (years.isEmpty || widget.onYearChanged == null) return const SizedBox.shrink();
    final totalSteps = years.length; // 0 = Toutes, 1..N = years
    final currentIdx = widget.selectedYear == null
        ? 0
        : (years.indexOf(widget.selectedYear!) + 1).clamp(0, totalSteps);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFFFF),
        border: Border(top: BorderSide(color: Color(0xFFF1E6D2))),
      ),
      child: Row(
        children: [
          const Icon(Icons.history_rounded, size: 16, color: Color(0xFFF97316)),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: currentIdx == 0
                  ? const Color(0xFFF1F5F9)
                  : const Color(0xFFF97316).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              currentIdx == 0 ? 'Toutes' : years[currentIdx - 1],
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: currentIdx == 0 ? const Color(0xFF475569) : const Color(0xFFF97316),
              ),
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              ),
              child: Slider(
                value: currentIdx.toDouble(),
                min: 0,
                max: totalSteps.toDouble(),
                divisions: totalSteps,
                activeColor: const Color(0xFFF97316),
                inactiveColor: const Color(0xFFE2E8F0),
                onChanged: (val) {
                  final idx = val.round();
                  widget.onYearChanged!(idx == 0 ? null : years[idx - 1]);
                },
              ),
            ),
          ),
          if (currentIdx != 0)
            InkWell(
              onTap: () => widget.onYearChanged!(null),
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.close_rounded, size: 16, color: Color(0xFF64748B)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFranceListView() {
    if (_franceRegions == null || _franceDepartments == null) {
      _loadFranceData();
      return const Center(child: CircularProgressIndicator(color: Color(0xFF0EA5E9)));
    }
    final evaluated = _evaluateFranceZones();
    final regions = List<FranceZoneStats>.from(evaluated.regions)
      ..sort((a, b) {
        if (a.hasContent != b.hasContent) return a.hasContent ? -1 : 1;
        final c = b.totalMedia.compareTo(a.totalMedia);
        return c != 0 ? c : a.zone.name.compareTo(b.zone.name);
      });

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: regions.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, idx) {
        final reg = regions[idx];
        final activeDepts = reg.childDepartments.where((d) => d.hasContent).length;
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _openFranceZoneDetails(reg),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: reg.hasContent ? const Color(0xFFF97316) : const Color(0xFFEBDDC6),
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: reg.hasContent
                        ? const Color(0xFFF97316).withValues(alpha: 0.14)
                        : const Color(0xFFF1F5F9),
                    child: Icon(
                      Icons.map_rounded,
                      size: 20,
                      color: reg.hasContent ? const Color(0xFFF97316) : const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reg.zone.name,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          reg.hasContent
                              ? '${reg.photoCount} photos · ${reg.videoCount} vidéos · ${reg.allFolders.length} dossier(s) · $activeDepts/${reg.childDepartments.length} dépt(s)'
                              : '${reg.childDepartments.length} départements · Aucun dossier assigné',
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Polygon> _buildFrancePolygons(List<FranceZoneStats> zones, {required bool isDeptLevel}) {
    final polys = <Polygon>[];
    for (final stat in zones) {
      final isDimmed = isDeptLevel &&
          _selectedFranceRegionCode != null &&
          stat.zone.regionCode != _selectedFranceRegionCode;
      final fillColor = stat.hasContent
          ? (isDeptLevel
              ? const Color(0xFFF97316).withValues(alpha: isDimmed ? 0.12 : 0.42)
              : const Color(0xFFF97316).withValues(alpha: 0.36))
          : (isDeptLevel
              ? const Color(0xFF0EA5E9).withValues(alpha: isDimmed ? 0.03 : 0.12)
              : const Color(0xFF0EA5E9).withValues(alpha: 0.14));
      final borderColor = stat.hasContent
          ? const Color(0xFFEA580C).withValues(alpha: isDimmed ? 0.35 : 0.95)
          : Colors.white.withValues(alpha: isDimmed ? 0.25 : 0.78);
      final strokeWidth = stat.hasContent ? (isDeptLevel ? 1.8 : 2.2) : (isDeptLevel ? 0.9 : 1.3);

      for (final pts in stat.zone.polygons) {
        polys.add(
          Polygon(
            points: pts,
            color: fillColor,
            borderColor: borderColor,
            borderStrokeWidth: strokeWidth,
          ),
        );
      }
    }
    return polys;
  }

  List<Marker> _buildFranceMarkers(List<FranceZoneStats> zones, {required bool isDeptLevel}) {
    final markers = <Marker>[];
    for (final stat in zones) {
      if (isDeptLevel &&
          _selectedFranceRegionCode != null &&
          stat.zone.regionCode != _selectedFranceRegionCode &&
          !stat.hasContent) {
        continue;
      }
      final z = stat.zone;
      final hasContent = stat.hasContent;
      if (isDeptLevel && !hasContent && _currentZoom < 7.6 && _selectedFranceRegionCode == null) {
        continue;
      }
      markers.add(
        Marker(
          point: z.center,
          width: isDeptLevel ? (hasContent ? 112 : 42) : 132,
          height: isDeptLevel ? (hasContent ? 36 : 24) : (hasContent ? 42 : 28),
          child: GestureDetector(
            onTap: () => _openFranceZoneDetails(stat),
            child: Center(
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isDeptLevel && !hasContent ? 5 : 7,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: hasContent
                      ? const Color(0xFFEA580C).withValues(alpha: 0.93)
                      : Colors.white.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: hasContent ? Colors.white : const Color(0xFFCBD5E1),
                    width: hasContent ? 1.3 : 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isDeptLevel
                          ? (hasContent ? '${z.code} · ${z.name}' : z.code)
                          : z.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: isDeptLevel ? 9.5 : 10,
                        fontWeight: FontWeight.w800,
                        color: hasContent ? Colors.white : const Color(0xFF1E293B),
                      ),
                    ),
                    if (hasContent)
                      Text(
                        '${stat.photoCount}p · ${stat.videoCount}v',
                        style: const TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return markers;
  }

  Widget _buildInteractiveMap(
    Map<String, CountryVisitStats> visitedByIso,
    List<CountryVisitStats> filteredCountries,
    List<WonderEvaluation> filteredWonders,
    bool isCompact,
  ) {
    final shapes = _shapes;
    if (shapes == null) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFF97316)),
      );
    }
    if (_isFranceMode && (_franceRegions == null || _franceDepartments == null)) {
      _loadFranceData();
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF0EA5E9)),
      );
    }

    final shapeByIso = {for (final s in shapes) s.iso3: s};
    final isFranceMode = _isFranceMode;
    final isWondersMode = _isWondersMode;
    final franceEvaluated = isFranceMode ? _evaluateFranceZones() : null;
    final isFranceDeptLevel = _isFranceDepartmentLevel;
    final activeFranceZones = franceEvaluated == null
        ? const <FranceZoneStats>[]
        : (isFranceDeptLevel
            ? (_selectedFranceRegionCode == null
                ? franceEvaluated.departments
                : franceEvaluated.departments
                    .where((d) => d.zone.regionCode == _selectedFranceRegionCode)
                    .toList())
            : franceEvaluated.regions);
    final bottomFranceZones = List<FranceZoneStats>.from(activeFranceZones)
      ..sort((a, b) {
        if (a.hasContent != b.hasContent) return a.hasContent ? -1 : 1;
        return a.zone.code.compareTo(b.zone.code);
      });

    final visitedPolygons = isFranceMode
        ? [
            ..._buildVisitedPolygons(
              shapes.where((s) => s.iso3 != 'FRA').toList(),
              visitedByIso,
              _highlightedIso,
            ),
            ..._buildFrancePolygons(
              isFranceDeptLevel ? franceEvaluated!.departments : franceEvaluated!.regions,
              isDeptLevel: isFranceDeptLevel,
            ),
          ]
        : _buildVisitedPolygons(shapes, visitedByIso, _highlightedIso);
    final routeLines = (!isFranceMode && _showRoutes && (widget.geoPhotos.length >= 2 || _currentZoom >= 4.0))
        ? _buildRoutePolylines(
            visitedCountries: widget.visitedCountries,
            shapeByIso: shapeByIso,
            geoPhotos: widget.geoPhotos,
          )
        : const <Polyline>[];
    final markers = isFranceMode
        ? _buildFranceMarkers(
            isFranceDeptLevel ? franceEvaluated!.departments : franceEvaluated!.regions,
            isDeptLevel: isFranceDeptLevel,
          )
        : (isWondersMode
            ? _buildWonderMapMarkers(filteredWonders, _openWonderDetails)
            : _buildPolarstepsMarkers(
      visitedByIso: visitedByIso,
      shapeByIso: shapeByIso,
      geoPhotos: widget.geoPhotos,
      currentZoom: _currentZoom,
      highlightedIso: _highlightedIso,
      onTapContinent: _focusContinent,
      onTapClusterZoom: (center) => _mapController.move(center, (_currentZoom + 1.8).clamp(3.0, 12.0)),
      onTapCountry: (stats) {
        final shape = shapeByIso[stats.meta.iso3];
        if (shape != null && _currentZoom < 4.5) {
          _mapController.move(shape.centerLatLng, 4.5);
        }
        _openCountryDetails(stats);
      },
      onTapGeoStep: (step) {
        _mapController.move(step.center, math.max(_currentZoom, 10.0));
        final matched = step.countryIso != null ? visitedByIso[step.countryIso] : null;
        if (matched != null) {
          _openCountryDetails(matched);
        } else {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFF1E293B),
              behavior: SnackBarBehavior.floating,
              content: Text(
                '${step.label} · ${step.count} photo${step.count > 1 ? 's' : ''}',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      },
    ));

    final tileUrl = _isSatellite
        ? 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'
        : 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Topo_Map/MapServer/tile/{z}/{y}/{x}';

    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: const LatLng(22.0, 12.0),
                  initialZoom: 2.2,
                  minZoom: 1.5,
                  maxZoom: 16.0,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  onPositionChanged: (pos, hasGesture) {
                    final nextZoom = pos.zoom;
                    final nextCenter = pos.center;
                    final zoomChanged = (nextZoom - _currentZoom).abs() > 0.12;
                    final wasOverFrance = _isViewportOverFrance;
                    final isNowOverFrance = nextCenter.latitude >= 41.0 &&
                        nextCenter.latitude <= 51.6 &&
                        nextCenter.longitude >= -5.6 &&
                        nextCenter.longitude <= 10.2;
                    if (zoomChanged || wasOverFrance != isNowOverFrance) {
                      setState(() {
                        _currentZoom = nextZoom;
                        _currentCenter = nextCenter;
                        if (nextZoom < 5.2 || !isNowOverFrance) {
                          _selectedFranceRegionCode = null;
                        }
                      });
                    } else {
                      _currentCenter = nextCenter;
                    }
                  },
                  onTap: (_, latLng) => _handleMapTapLatLng(latLng, visitedByIso),
                ),
                children: [
                  TileLayer(
                    urlTemplate: tileUrl,
                    userAgentPackageName: 'com.gallerie.mediasfamilly',
                    maxZoom: 18,
                  ),
                  if (visitedPolygons.isNotEmpty)
                    PolygonLayer(polygons: visitedPolygons),
                  if (routeLines.isNotEmpty)
                    PolylineLayer(polylines: routeLines),
                  MarkerLayer(markers: markers),
                ],
              ),
              Positioned(
                right: 12,
                bottom: 12,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FloatingActionButton.small(
                      heroTag: 'map_style_toggle',
                      backgroundColor: _isSatellite
                          ? const Color(0xFF0EA5E9)
                          : Colors.white.withValues(alpha: 0.95),
                      foregroundColor: _isSatellite ? Colors.white : const Color(0xFF1E293B),
                      tooltip: _isSatellite ? 'Fond Plan (Voyager)' : 'Fond Satellite',
                      onPressed: () => setState(() => _isSatellite = !_isSatellite),
                      child: Icon(_isSatellite ? Icons.map_outlined : Icons.satellite_alt_rounded, size: 18),
                    ),
                    const SizedBox(height: 6),
                    FloatingActionButton.small(
                      heroTag: 'map_zoom_in',
                      backgroundColor: Colors.white.withValues(alpha: 0.95),
                      foregroundColor: const Color(0xFF1E293B),
                      tooltip: 'Zoomer',
                      onPressed: () => _stepZoom(1.2),
                      child: const Icon(Icons.add, size: 18),
                    ),
                    const SizedBox(height: 6),
                    FloatingActionButton.small(
                      heroTag: 'map_zoom_out',
                      backgroundColor: Colors.white.withValues(alpha: 0.95),
                      foregroundColor: const Color(0xFF1E293B),
                      tooltip: 'Dézoomer',
                      onPressed: () => _stepZoom(-1.2),
                      child: const Icon(Icons.remove, size: 18),
                    ),
                    const SizedBox(height: 6),
                    FloatingActionButton.small(
                      heroTag: 'map_reset_zoom',
                      backgroundColor: Colors.white.withValues(alpha: 0.95),
                      foregroundColor: const Color(0xFFF97316),
                      tooltip: isFranceMode ? 'Recentrer sur la France' : 'Réinitialiser la vue',
                      onPressed: () {
                        if (isFranceMode) {
                          setState(() {
                            _selectedFranceRegionCode = null;
                            _currentZoom = 5.6;
                          });
                          _mapController.move(const LatLng(46.6, 2.5), 5.6);
                        } else {
                          _focusContinent('Monde');
                        }
                      },
                      child: const Icon(Icons.fit_screen_rounded, size: 18),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 12,
                top: 10,
                right: 60,
                child: isFranceMode
                    ? Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.95),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () {
                                    setState(() {
                                      _selectedFranceRegionCode = null;
                                      _currentZoom = 5.6;
                                    });
                                    _mapController.move(const LatLng(46.6, 2.5), 5.6);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: !isFranceDeptLevel ? const Color(0xFF0EA5E9) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Régions (13)',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: !isFranceDeptLevel ? Colors.white : const Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () {
                                    final nextZoom = math.max(_currentZoom, 7.2);
                                    setState(() => _currentZoom = nextZoom);
                                    _mapController.move(_mapController.camera.center, nextZoom);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isFranceDeptLevel ? const Color(0xFFF97316) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Départements (96)',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: isFranceDeptLevel ? Colors.white : const Color(0xFF475569),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_selectedFranceRegionCode != null)
                            Builder(
                              builder: (_) {
                                final reg = franceEvaluated?.regions
                                    .where((r) => r.zone.code == _selectedFranceRegionCode)
                                    .firstOrNull;
                                return InputChip(
                                  label: Text(
                                    reg != null ? reg.zone.name : 'Région',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                                  ),
                                  backgroundColor: const Color(0xFF0284C7),
                                  deleteIconColor: Colors.white,
                                  onDeleted: () => setState(() => _selectedFranceRegionCode = null),
                                  visualDensity: VisualDensity.compact,
                                );
                              },
                            ),
                        ],
                      )
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFF97316),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isWondersMode
                                    ? 'Merveilles du Monde · Touchez une icône pour découvrir'
                                    : (_currentZoom < 3.0
                                        ? 'Vue Monde · Touchez un groupe pour zoomer'
                                        : (_currentZoom >= 5.8 && widget.geoPhotos.isNotEmpty
                                            ? 'Étapes GPS & Pays · Touchez un pin'
                                            : 'Pays visités · Touchez une vignette')),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF334155),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
        if (!isWondersMode && !isFranceMode) _buildYearSliderBar(),
        Container(
          height: isCompact ? 62 : 66,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(
            color: Color(0xFFFFF7E8),
            border: Border(top: BorderSide(color: Color(0xFFF1E6D2))),
          ),
          child: isFranceMode
              ? ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: bottomFranceZones.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final stat = bottomFranceZones[idx];
                    final z = stat.zone;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        final targetZoom = isFranceDeptLevel ? math.max(_currentZoom, 8.2) : 6.4;
                        _mapController.move(z.center, targetZoom);
                        _openFranceZoneDetails(stat);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: stat.hasContent
                              ? const Color(0xFFF97316).withValues(alpha: 0.14)
                              : const Color(0xFFF6EFE2).withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: stat.hasContent
                                ? const Color(0xFFF97316)
                                : const Color(0xFFCBD5E1),
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              z.displayLabel,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            Text(
                              stat.hasContent
                                  ? '${stat.photoCount}p · ${stat.videoCount}v · ${stat.allFolders.length} doss.'
                                  : (isFranceDeptLevel ? 'Département' : '${stat.childDepartments.length} dépts'),
                              style: TextStyle(
                                fontSize: 10,
                                color: stat.hasContent ? const Color(0xFFEA580C) : const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                )
              : isWondersMode
              ? ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: filteredWonders.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final eval = filteredWonders[idx];
                    final w = eval.wonder;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _openWonderDetails(eval),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: eval.isVisited
                              ? const Color(0xFF10B981).withValues(alpha: 0.14)
                              : const Color(0xFFF6EFE2).withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: eval.isVisited
                                ? const Color(0xFF10B981)
                                : const Color(0xFFD97706).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(w.flag, style: const TextStyle(fontSize: 17)),
                            const SizedBox(width: 7),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  w.name,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1E293B),
                                  ),
                                ),
                                Text(
                                  eval.isVisited
                                      ? '✅ ${eval.validationSource}'
                                      : switch (w.category) {
                                          WonderCategory.modern => '✨ Moderne',
                                          WonderCategory.nature => '🌿 Nature',
                                          WonderCategory.ancient => '🏺 Antique',
                                        },
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: eval.isVisited ? const Color(0xFF059669) : const Color(0xFFD97706),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                )
              : ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: filteredCountries.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              final c = filteredCountries[idx];
              final isSelected = _highlightedIso == c.meta.iso3;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  final shape = shapeByIso[c.meta.iso3];
                  if (shape != null) {
                    _mapController.move(shape.centerLatLng, math.max(_currentZoom, 4.5));
                  }
                  _openCountryDetails(c);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF0EA5E9).withValues(alpha: 0.24)
                        : const Color(0xFFF6EFE2).withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFFF97316)
                          : const Color(0xFFF97316).withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(c.meta.flag, style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 7),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.meta.nameFr,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          Text(
                            '${c.photoCount}p${c.videoCount > 0 ? ' · ${c.videoCount}v' : ''}',
                            style: const TextStyle(fontSize: 10, color: Color(0xFF0284C7)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CountryDetailSheet extends StatefulWidget {
  final CountryVisitStats stats;
  final List<TravelJournalEntry> journalEntries;
  final VoidCallback onAddJournalEntry;
  final ScrollController scrollController;
  final void Function(String albumId) onOpenAlbum;
  final VoidCallback onOpenCountryMedia;
  final VoidCallback? onDeleteCountry;
  final VoidCallback? onExploreFranceRegions;
  final VoidCallback onClose;

  const _CountryDetailSheet({
    required this.stats,
    this.journalEntries = const [],
    required this.onAddJournalEntry,
    required this.scrollController,
    required this.onOpenAlbum,
    required this.onOpenCountryMedia,
    this.onDeleteCountry,
    this.onExploreFranceRegions,
    required this.onClose,
  });

  @override
  State<_CountryDetailSheet> createState() => _CountryDetailSheetState();
}

class _CountryDetailSheetState extends State<_CountryDetailSheet> {
  int _slideIndex = 0;

  @override
  Widget build(BuildContext context) {
    final stats = widget.stats;
    final slides = stats.slideshowPhotos;
    final currentSlide = slides.isNotEmpty ? slides[_slideIndex % slides.length] : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 10),
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: Color(0xFFCBD5E1),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 10),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0xFF0EA5E9).withOpacity(0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF97316).withOpacity(0.45)),
                ),
                alignment: Alignment.center,
                child: Text(stats.meta.flag, style: const TextStyle(fontSize: 28)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stats.meta.nameFr,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        _infoChip(Icons.location_city_outlined, stats.meta.capital, const Color(0xFF475569)),
                        _infoChip(Icons.groups_outlined, stats.meta.population, const Color(0xFF475569)),
                        _infoChip(Icons.public_rounded, stats.meta.continent, const Color(0xFF64748B)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        if (stats.photoCount > 0)
                          _infoChip(Icons.photo_library_outlined, '${stats.photoCount} photos', const Color(0xFFF97316)),
                        if (stats.videoCount > 0)
                          _infoChip(Icons.videocam_outlined, '${stats.videoCount} vidéos', const Color(0xFF8B5CF6)),
                      ],
                    ),
                  ],
                ),
              ),
              if (widget.onDeleteCountry != null)
                IconButton(
                  onPressed: widget.onDeleteCountry,
                  tooltip: 'Supprimer ce pays de la carte',
                  icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444)),
                ),
              IconButton(
                onPressed: widget.onClose,
                icon: const Icon(Icons.close, color: Color(0xFF64748B)),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFF1E6D2)),
        Expanded(
          child: ListView(
            controller: widget.scrollController,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              if (widget.onExploreFranceRegions != null) ...[
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0284C7),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: widget.onExploreFranceRegions,
                  icon: const Icon(Icons.zoom_in_map_rounded, size: 18),
                  label: const Text(
                    'Explorer la France par Régions & Départements',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              // Slideshow ("mode diapo" with prev/next arrows from Thématique / Pays)
              if (currentSlide != null && (currentSlide.largePreviewUrl ?? currentSlide.thumbnailUrl) != null) ...[
                Row(
                  children: [
                    const Text(
                      'DÉCOUVERTE DU PAYS (DIAPORAMA)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${(_slideIndex % slides.length) + 1} / ${slides.length}',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF0284C7), fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  height: 200,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Color(0xFFEBDDC6)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        currentSlide.largePreviewUrl ?? currentSlide.thumbnailUrl!,
                        key: ValueKey(currentSlide.id),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Center(
                          child: Icon(Icons.image_outlined, color: Color(0xFFCBD5E1), size: 36),
                        ),
                      ),
                      Positioned(
                        left: 8,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: Colors.black.withOpacity(0.6),
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.chevron_left, color: Colors.white),
                              onPressed: () {
                                setState(() {
                                  _slideIndex = (_slideIndex - 1 + slides.length) % slides.length;
                                });
                              },
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 8,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: Colors.black.withOpacity(0.6),
                            child: IconButton(
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.chevron_right, color: Colors.white),
                              onPressed: () {
                                setState(() {
                                  _slideIndex = (_slideIndex + 1) % slides.length;
                                });
                              },
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [Colors.black.withOpacity(0.8), Colors.transparent],
                            ),
                          ),
                          child: Text(
                            currentSlide.filename,
                            style: const TextStyle(fontSize: 11, color: Colors.white),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],

              if (stats.discoveryAlbum != null) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF0284C7),
                      backgroundColor: const Color(0xFFE0F2FE),
                      side: const BorderSide(color: Color(0xFF7DD3FC)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => widget.onOpenAlbum(stats.discoveryAlbum!.albumId),
                    icon: const Icon(Icons.explore_rounded, size: 18),
                    label: Text(
                      'Découverte du pays (${stats.discoveryAlbum!.photoCount} photos sans personnes)',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'CARNET DE VOYAGE (${widget.journalEntries.length})',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: widget.onAddJournalEntry,
                    icon: const Icon(Icons.edit_note_rounded, size: 16, color: Color(0xFFF97316)),
                    label: const Text(
                      'Écrire un récit',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFFF97316)),
                    ),
                  ),
                ],
              ),
              if (widget.journalEntries.isNotEmpty)
                ...widget.journalEntries.map(
                  (entry) => Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7E8),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFF1E6D2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                entry.title,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF1E293B)),
                              ),
                            ),
                            Text(
                              '${transportEmoji(entry.transport)} ${moodEmoji(entry.mood)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                        if (entry.dateLabel.isNotEmpty)
                          Text(
                            entry.dateLabel,
                            style: const TextStyle(fontSize: 11, color: Color(0xFFF97316), fontWeight: FontWeight.w600),
                          ),
                        if (entry.story.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            entry.story,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text(
                    'ALBUMS DE VACANCES',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${stats.albums.length} ${stats.albums.length > 1 ? 'albums' : 'album'}',
                    style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (stats.albums.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Color(0xFFFFF7E8),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Color(0xFFF1E6D2)),
                  ),
                  child: const Text(
                    'Aucun album de voyage rattaché pour le moment.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                )
              else
                ...stats.albums.map((alb) {
                  final dateLabel = alb.dateRange ?? alb.dateHint;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: const Color(0xFFF6EFE2).withOpacity(0.75),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => widget.onOpenAlbum(alb.albumId),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  width: 46,
                                  height: 46,
                                  color: Colors.white,
                                  child: alb.coverThumbUrl != null
                                      ? Image.network(alb.coverThumbUrl!, fit: BoxFit.cover, cacheWidth: 100)
                                      : Icon(
                                          alb.isFolder ? Icons.folder_rounded : Icons.photo_album_outlined,
                                          color: alb.isFolder ? const Color(0xFFFBBF24) : const Color(0xFFF97316),
                                          size: 22,
                                        ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            alb.name,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF1E293B),
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: alb.sourceLabel == 'Années'
                                                ? const Color(0xFF6366F1).withOpacity(0.16)
                                                : const Color(0xFF0EA5E9).withOpacity(0.16),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            alb.sourceLabel,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w600,
                                              color: alb.sourceLabel == 'Années'
                                                  ? const Color(0xFF4F46E5)
                                                  : const Color(0xFF0284C7),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        if (dateLabel != null) ...[
                                          const Icon(Icons.calendar_today_outlined, size: 11, color: Color(0xFFF97316)),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              dateLabel,
                                              style: const TextStyle(fontSize: 11, color: Color(0xFFEA580C), fontWeight: FontWeight.w500),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                        ],
                                        Text(
                                          '${alb.photoCount > 0 ? '${alb.photoCount} photos' : ''}${alb.photoCount > 0 && alb.videoCount > 0 ? ' · ' : ''}${alb.videoCount > 0 ? '${alb.videoCount} vidéos' : ''}',
                                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8), size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0EA5E9),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: widget.onOpenCountryMedia,
              icon: const Icon(Icons.grid_view_rounded, size: 18),
              label: Text(
                'Voir tous les médias (${stats.totalMedia})',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _infoChip(IconData icon, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12.5, color: color),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 11.5, color: color, fontWeight: FontWeight.w500)),
      ],
    );
  }
}

class _GeoStepPin {
  final LatLng center;
  final String label;
  final String? thumbUrl;
  final int count;
  final String? countryIso;
  final String captureDate;

  const _GeoStepPin({
    required this.center,
    required this.label,
    this.thumbUrl,
    required this.count,
    this.countryIso,
    this.captureDate = '',
  });
}

LatLng _continentLatLngCenter(String continent) {
  switch (continent) {
    case 'Europe':
      return const LatLng(49.0, 12.0);
    case 'Afrique':
      return const LatLng(6.0, 18.0);
    case 'Amériques':
      return const LatLng(12.0, -72.0);
    case 'Asie':
      return const LatLng(32.0, 88.0);
    case 'Océanie':
      return const LatLng(-24.0, 138.0);
    default:
      return const LatLng(22.0, 12.0);
  }
}

List<Polygon> _buildVisitedPolygons(
  List<_CountryGeoShape> shapes,
  Map<String, CountryVisitStats> visitedByIso,
  String? highlightedIso,
) {
  final polygons = <Polygon>[];
  for (final s in shapes) {
    if (!visitedByIso.containsKey(s.iso3)) continue;
    final isHighlighted = s.iso3 == highlightedIso;
    for (final pts in s.polygonsLatLng) {
      polygons.add(
        Polygon(
          points: pts,
          color: isHighlighted
              ? const Color(0xFFFBBF24).withValues(alpha: 0.34)
              : const Color(0xFF0EA5E9).withValues(alpha: 0.18),
          borderColor: isHighlighted ? const Color(0xFFF97316) : Colors.white.withValues(alpha: 0.85),
          borderStrokeWidth: isHighlighted ? 2.0 : 1.1,
        ),
      );
    }
  }
  return polygons;
}

List<_GeoStepPin> _buildGeoSteps(List<MapGeoPhoto> geoPhotos) {
  if (geoPhotos.isEmpty) return const [];
  final Map<String, List<MapGeoPhoto>> buckets = {};
  for (final p in geoPhotos) {
    final day = p.captureDate.length >= 10 ? p.captureDate.substring(0, 10) : '';
    final latKey = (p.latitude * 20).round(); // ~0.05 deg (~5 km)
    final lonKey = (p.longitude * 20).round();
    final key = '$day|$latKey|$lonKey';
    buckets.putIfAbsent(key, () => []).add(p);
  }

  final steps = <_GeoStepPin>[];
  for (final entry in buckets.values) {
    double sumLat = 0;
    double sumLon = 0;
    String? thumb;
    String? city;
    String? country;
    String dt = '';
    for (final p in entry) {
      sumLat += p.latitude;
      sumLon += p.longitude;
      thumb ??= p.thumbnailUrl;
      city ??= (p.city != null && p.city!.isNotEmpty) ? p.city : null;
      country ??= (p.country != null && p.country!.isNotEmpty) ? p.country : null;
      if (dt.isEmpty && p.captureDate.isNotEmpty) dt = p.captureDate;
    }
    final iso = country != null ? matchCountryMeta(country)?.iso3 : null;
    final label = city ?? country ?? 'Étape GPS';
    steps.add(_GeoStepPin(
      center: LatLng(sumLat / entry.length, sumLon / entry.length),
      label: label,
      thumbUrl: thumb,
      count: entry.length,
      countryIso: iso,
      captureDate: dt,
    ));
  }
  steps.sort((a, b) => a.captureDate.compareTo(b.captureDate));
  return steps;
}

List<Polyline> _buildRoutePolylines({
  required List<CountryVisitStats> visitedCountries,
  required Map<String, _CountryGeoShape> shapeByIso,
  required List<MapGeoPhoto> geoPhotos,
}) {
  final pts = <LatLng>[];
  if (geoPhotos.length >= 2) {
    final steps = _buildGeoSteps(geoPhotos);
    for (final s in steps) {
      pts.add(s.center);
    }
  } else {
    final sorted = [...visitedCountries]..sort((a, b) {
        final ta = a.albums.isNotEmpty ? a.albums.first.sortTimestamp : 0;
        final tb = b.albums.isNotEmpty ? b.albums.first.sortTimestamp : 0;
        return ta.compareTo(tb);
      });
    for (final c in sorted) {
      final shape = shapeByIso[c.meta.iso3];
      if (shape != null) pts.add(shape.centerLatLng);
    }
  }

  if (pts.length < 2) return const [];
  return [
    Polyline(
      points: pts,
      color: Colors.white.withValues(alpha: 0.85),
      strokeWidth: 4.5,
    ),
    Polyline(
      points: pts,
      color: const Color(0xFFF97316),
      strokeWidth: 2.5,
    ),
  ];
}

String? _pickCountryThumb(CountryVisitStats stats) {
  for (final p in stats.slideshowPhotos) {
    if (p.thumbnailUrl != null) return p.thumbnailUrl;
  }
  for (final a in stats.albums) {
    if (a.coverThumbUrl != null) return a.coverThumbUrl;
  }
  return stats.discoveryAlbum?.coverThumbUrl;
}

List<Marker> _buildPolarstepsMarkers({
  required Map<String, CountryVisitStats> visitedByIso,
  required Map<String, _CountryGeoShape> shapeByIso,
  required List<MapGeoPhoto> geoPhotos,
  required double currentZoom,
  required String? highlightedIso,
  required void Function(String continent) onTapContinent,
  required void Function(LatLng center) onTapClusterZoom,
  required void Function(CountryVisitStats stats) onTapCountry,
  required void Function(_GeoStepPin step) onTapGeoStep,
}) {
  // Zoom < 2.5 : Continent summary clusters with Polarsteps photo pin
  if (currentZoom < 2.5) {
    final Map<String, List<CountryVisitStats>> byContinent = {};
    for (final c in visitedByIso.values) {
      byContinent.putIfAbsent(c.meta.continent, () => []).add(c);
    }
    return byContinent.entries.map((entry) {
      final list = [...entry.value]..sort((a, b) => b.totalMedia.compareTo(a.totalMedia));
      final total = list.fold<int>(0, (acc, c) => acc + c.totalMedia);
      final center = _continentLatLngCenter(entry.key);
      final thumb = _pickCountryThumb(list.first);
      return Marker(
        point: center,
        width: 145,
        height: 68,
        child: GestureDetector(
          onTap: () => onTapContinent(entry.key),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PolarstepsPhotoPin(
                thumbUrl: thumb,
                fallbackText: list.first.meta.flag,
                count: total,
                isHighlighted: false,
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E7490).withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1.2),
                ),
                child: Text(
                  '${entry.key} (${list.length})',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }).toList();
  }

  // Zoom >= 5.8 and GPS steps exist : show GPS step photo pins + fallback countries without GPS
  if (currentZoom >= 5.8 && geoPhotos.isNotEmpty) {
    final steps = _buildGeoSteps(geoPhotos);
    final markers = <Marker>[];
    final isosWithGps = <String>{};
    for (final s in steps) {
      if (s.countryIso != null) isosWithGps.add(s.countryIso!);
      markers.add(
        Marker(
          point: s.center,
          width: 60,
          height: 60,
          child: GestureDetector(
            onTap: () => onTapGeoStep(s),
            child: _PolarstepsPhotoPin(
              thumbUrl: s.thumbUrl,
              fallbackText: '📍',
              count: s.count,
              isHighlighted: false,
            ),
          ),
        ),
      );
    }
    for (final entry in visitedByIso.entries) {
      if (isosWithGps.contains(entry.key)) continue;
      final shape = shapeByIso[entry.key];
      if (shape == null) continue;
      final stats = entry.value;
      markers.add(
        Marker(
          point: shape.centerLatLng,
          width: 64,
          height: 64,
          child: GestureDetector(
            onTap: () => onTapCountry(stats),
            child: _PolarstepsPhotoPin(
              thumbUrl: _pickCountryThumb(stats),
              fallbackText: stats.meta.flag,
              badgeText: stats.meta.flag,
              count: stats.totalMedia,
              isHighlighted: highlightedIso == stats.meta.iso3,
            ),
          ),
        ),
      );
    }
    return markers;
  }

  // Zoom 3.0..5.8 (or no GPS yet): Polarsteps circular photo pins per country (with spatial merge if < threshold)
  final mergeDeg = 18.0 / currentZoom;
  final visitedShapes = shapeByIso.values
      .where((s) => visitedByIso.containsKey(s.iso3))
      .toList()
    ..sort((a, b) => visitedByIso[b.iso3]!.totalMedia.compareTo(visitedByIso[a.iso3]!.totalMedia));

  final clusters = <({double sumLat, double sumLon, List<CountryVisitStats> list})>[];
  for (final s in visitedShapes) {
    final stats = visitedByIso[s.iso3]!;
    int targetIdx = -1;
    double bestDist = double.infinity;
    for (int i = 0; i < clusters.length; i++) {
      final cLat = clusters[i].sumLat / clusters[i].list.length;
      final cLon = clusters[i].sumLon / clusters[i].list.length;
      final d = math.sqrt(
        math.pow(cLat - s.centerLatLng.latitude, 2) +
            math.pow(cLon - s.centerLatLng.longitude, 2),
      );
      if (d <= mergeDeg && d < bestDist) {
        bestDist = d;
        targetIdx = i;
      }
    }
    if (targetIdx == -1) {
      clusters.add((
        sumLat: s.centerLatLng.latitude,
        sumLon: s.centerLatLng.longitude,
        list: [stats],
      ));
    } else {
      final prev = clusters[targetIdx];
      clusters[targetIdx] = (
        sumLat: prev.sumLat + s.centerLatLng.latitude,
        sumLon: prev.sumLon + s.centerLatLng.longitude,
        list: [...prev.list, stats],
      );
    }
  }

  return clusters.map((cl) {
    final center = LatLng(cl.sumLat / cl.list.length, cl.sumLon / cl.list.length);
    if (cl.list.length == 1) {
      final stats = cl.list.first;
      return Marker(
        point: center,
        width: 64,
        height: 64,
        child: GestureDetector(
          onTap: () => onTapCountry(stats),
          child: _PolarstepsPhotoPin(
            thumbUrl: _pickCountryThumb(stats),
            fallbackText: stats.meta.flag,
            badgeText: stats.meta.flag,
            count: stats.totalMedia,
            isHighlighted: highlightedIso == stats.meta.iso3,
          ),
        ),
      );
    }
    final total = cl.list.fold<int>(0, (acc, c) => acc + c.totalMedia);
    final flags = cl.list.take(3).map((e) => e.meta.flag).join();
    return Marker(
      point: center,
      width: 110,
      height: 38,
      child: GestureDetector(
        onTap: () => onTapClusterZoom(center),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF0E7490).withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              '$flags · $total',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }).toList();
}

class _PolarstepsPhotoPin extends StatelessWidget {
  final String? thumbUrl;
  final String fallbackText;
  final String? badgeText;
  final int count;
  final bool isHighlighted;

  const _PolarstepsPhotoPin({
    this.thumbUrl,
    required this.fallbackText,
    this.badgeText,
    required this.count,
    this.isHighlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFF8FAFC),
            border: Border.all(
              color: isHighlighted ? const Color(0xFFF97316) : Colors.white,
              width: 3,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipOval(
            child: thumbUrl != null
                ? Image.network(
                    thumbUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Center(
                      child: Text(fallbackText, style: const TextStyle(fontSize: 20)),
                    ),
                  )
                : Center(
                    child: Text(fallbackText, style: const TextStyle(fontSize: 20)),
                  ),
          ),
        ),
        if (badgeText != null)
          Positioned(
            left: 2,
            bottom: 2,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 3,
                  ),
                ],
              ),
              child: Text(badgeText!, style: const TextStyle(fontSize: 10)),
            ),
          ),
        Positioned(
          right: 0,
          top: 2,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
            decoration: BoxDecoration(
              color: const Color(0xFFF97316),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white, width: 1.4),
            ),
            child: Text(
              count > 999 ? '${(count / 1000).toStringAsFixed(1)}k' : '$count',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

List<Marker> _buildWonderMapMarkers(
  List<WonderEvaluation> wonders,
  void Function(WonderEvaluation eval) onTapWonder,
) {
  return wonders.map((eval) {
    final w = eval.wonder;
    final userThumb = eval.resolvedCoverThumbUrl;
    return Marker(
      point: LatLng(w.lat, w.lon),
      width: 66,
      height: 66,
      child: GestureDetector(
        onTap: () => onTapWonder(eval),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFF8FAFC),
                border: Border.all(
                  color: eval.isVisited
                      ? const Color(0xFF10B981)
                      : (w.category == WonderCategory.nature
                          ? const Color(0xFF059669)
                          : const Color(0xFFD97706)),
                  width: 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipOval(
                child: WonderCoverImage(
                  wonder: w,
                  userPhotoUrl: userThumb,
                  fallbackFlagSize: 20,
                ),
              ),
            ),
            Positioned(
              left: 2,
              bottom: 2,
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Text(w.flag, style: const TextStyle(fontSize: 10)),
              ),
            ),
            Positioned(
              right: 0,
              top: 2,
              child: Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: eval.isVisited ? const Color(0xFF10B981) : const Color(0xFFD97706),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.4),
                ),
                child: Icon(
                  eval.isVisited ? Icons.check_rounded : Icons.account_balance_rounded,
                  size: 10,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }).toList();
}