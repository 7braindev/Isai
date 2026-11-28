import '../models/models.dart';
import '../util/relevance_engine.dart';
import 'editorial_playlists_catalog.dart';
import 'gaana_pettai_catalog.dart';
import 'idhayam_pesuthey_catalog.dart';
import 'irai_isai_catalog.dart';
import 'iravu_melodies_catalog.dart';
import 'jannal_ora_payanam_catalog.dart';
import 'kadhal_vibes_catalog.dart';
import 'mass_mode_catalog.dart';
import 'pudhu_udhayam_catalog.dart';
import 'school_days_memories_catalog.dart';
import 'semma_kuthu_catalog.dart';
import 'latest_releases_catalog.dart';

class CatalogResolver {
  CatalogResolver._();

  static List<Song> getPreSeededSongs(String playlistId, String title) {
    final idNorm = playlistId.toLowerCase().trim();
    final titleNorm = title.toLowerCase().trim();

    if (idNorm.contains('kadhal-vibes') || titleNorm.contains('kadhal vibe')) {
      return KadhalVibesCatalog.songs;
    }
    if (idNorm.contains('idhayam-pesuthey') || titleNorm.contains('idhayam pesuthe')) {
      return IdhayamPesutheyCatalog.songs;
    }
    if (idNorm.contains('semma-kuthu') || titleNorm.contains('semma kuthu')) {
      return SemmaKuthuCatalog.songs;
    }
    if (idNorm.contains('mass-mode') || titleNorm.contains('mass mode')) {
      return MassModeCatalog.songs;
    }
    if (idNorm.contains('gaana-pettai') || titleNorm.contains('gaana pettai')) {
      return GaanaPettaiCatalog.songs;
    }
    if (idNorm.contains('jannal-ora-payanam') || titleNorm.contains('jannal ora payanam')) {
      return JannalOraPayanamCatalog.songs;
    }
    if (idNorm.contains('iravu-melodies') || titleNorm.contains('iravu melod')) {
      return IravuMelodiesCatalog.songs;
    }
    if (idNorm.contains('pudhu-udhayam') || titleNorm.contains('pudhu udhayam')) {
      return PudhuUdhayamCatalog.songs;
    }
    if (idNorm.contains('irai-isai') || titleNorm.contains('irai isai')) {
      return IraiIsaiCatalog.songs;
    }
    if (idNorm.contains('school-days-memories') || titleNorm.contains('school days')) {
      return SchoolDaysMemoriesCatalog.songs;
    }
    if (idNorm.contains('latest') || idNorm.contains('new-release') || titleNorm.contains('latest') || titleNorm.contains('new release')) {
      return LatestReleasesCatalog.songs;
    }

    return const [];
  }

  static List<Song> getSongsByMood(SongMood mood) {
    switch (mood) {
      case SongMood.melodyRomance:
        return [
          ...KadhalVibesCatalog.songs,
          ...IdhayamPesutheyCatalog.songs,
          ...IravuMelodiesCatalog.songs,
          ...JannalOraPayanamCatalog.songs,
          ...SchoolDaysMemoriesCatalog.songs,
        ];
      case SongMood.partyKuthu:
        return [
          ...SemmaKuthuCatalog.songs,
          ...GaanaPettaiCatalog.songs,
          ...MassModeCatalog.songs,
        ];
      case SongMood.ganaFolk:
        return [
          ...GaanaPettaiCatalog.songs,
          ...SemmaKuthuCatalog.songs,
        ];
      case SongMood.introMass:
        return [
          ...MassModeCatalog.songs,
          ...SemmaKuthuCatalog.songs,
          ...PudhuUdhayamCatalog.songs,
        ];
      case SongMood.sadHeartbreak:
        return [
          ...IdhayamPesutheyCatalog.songs,
          ...IravuMelodiesCatalog.songs,
          ...KadhalVibesCatalog.songs,
        ];
      case SongMood.motivationInspiring:
        return [
          ...PudhuUdhayamCatalog.songs,
          ...MassModeCatalog.songs,
        ];
      case SongMood.devotional:
        return [
          ...IraiIsaiCatalog.songs,
        ];
      case SongMood.general:
        return [
          ...KadhalVibesCatalog.songs,
          ...MassModeCatalog.songs,
          ...SemmaKuthuCatalog.songs,
          ...JannalOraPayanamCatalog.songs,
          ...LatestReleasesCatalog.songs,
        ];
    }
  }

  static List<SearchPlaylistItem> getFeaturedPlaylists({String language = 'Tamil'}) {
    final langNorm = language.toLowerCase().trim();
    final matching = EditorialPlaylistsCatalog.allPlaylists.where((p) =>
      p.language.toLowerCase().trim() == langNorm
    ).toList();
    return matching.isNotEmpty ? matching : EditorialPlaylistsCatalog.allPlaylists;
  }

  static Song? findSongInAllCatalogs(String videoId, {String? title}) {
    final allSongs = [
      ...KadhalVibesCatalog.songs,
      ...IdhayamPesutheyCatalog.songs,
      ...SemmaKuthuCatalog.songs,
      ...MassModeCatalog.songs,
      ...GaanaPettaiCatalog.songs,
      ...JannalOraPayanamCatalog.songs,
      ...IravuMelodiesCatalog.songs,
      ...PudhuUdhayamCatalog.songs,
      ...IraiIsaiCatalog.songs,
      ...SchoolDaysMemoriesCatalog.songs,
      ...LatestReleasesCatalog.songs,
    ];

    if (videoId.isNotEmpty) {
      for (final s in allSongs) {
        if (s.videoId == videoId && s.audioUrl != null && s.audioUrl!.isNotEmpty) {
          return s;
        }
      }
    }
    if (title != null && title.trim().isNotEmpty) {
      final tNorm = title.trim().toLowerCase();
      for (final s in allSongs) {
        if (s.title.toLowerCase().contains(tNorm) && s.audioUrl != null && s.audioUrl!.isNotEmpty) {
          return s;
        }
      }
    }
    return null;
  }
}

