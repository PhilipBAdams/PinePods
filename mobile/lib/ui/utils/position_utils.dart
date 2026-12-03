// lib/ui/utils/position_utils.dart
import 'package:flutter/material.dart';
import 'package:pinepods_mobile/entities/episode.dart';
import 'package:pinepods_mobile/entities/pending_action.dart';
import 'package:pinepods_mobile/entities/pinepods_episode.dart';
import 'package:pinepods_mobile/repository/repository.dart';
import 'package:pinepods_mobile/services/global_services.dart';
import 'package:pinepods_mobile/services/logging/app_logger.dart';
import 'package:pinepods_mobile/services/pinepods/pinepods_service.dart';
import 'package:pinepods_mobile/bloc/podcast/podcast_bloc.dart';
import 'package:pinepods_mobile/ui/utils/local_download_utils.dart';
import 'package:provider/provider.dart';

/// Utility class for managing episode position synchronization and display
class PositionUtils {
  static final AppLogger _logger = AppLogger();

  /// Generate consistent GUID for PinePods episodes
  static String generateEpisodeGuid(PinepodsEpisode episode) {
    return 'pinepods_${episode.episodeId}';
  }

  /// Locally stored PinePods rows grouped by server episode id.
  static Future<({Repository? repository, Map<int, List<Episode>> rowsById})> _localRows(
    BuildContext context,
  ) async {
    try {
      final podcastBloc = Provider.of<PodcastBloc>(context, listen: false);
      final repository = podcastBloc.podcastService.repository;
      final local = await repository.findPinepodsEpisodes();
      final byId = <int, List<Episode>>{};
      for (final ep in local) {
        final id = LocalDownloadUtils.episodeIdFromGuid(ep.guid);
        if (id != 0) (byId[id] ??= []).add(ep);
      }
      return (repository: repository, rowsById: byId);
    } catch (e) {
      _logger.error('PositionUtils', 'Error loading local positions', e.toString());
      return (repository: null, rowsById: const <int, List<Episode>>{});
    }
  }

  /// Pending outbox progress entries keyed by `(episodeId, isYoutube)`.
  static Future<Map<(int, bool), PendingAction>> _pendingByEpisode(Repository? repository) async {
    try {
      final repo = repository ?? GlobalServices.offlineActionQueue?.repository;
      if (repo == null) return const {};
      final actions = await repo.getPendingActions();
      return {
        for (final a in actions)
          if (a.type == PendingActionType.recordPosition) (a.episodeId, a.isYoutube): a,
      };
    } catch (_) {
      return const {};
    }
  }

  /// Enrich a list of episodes with the latched position across unsynced outbox
  /// progress, local download rows, and server state. When the server has moved
  /// ahead of an already-synced local download, latch the local download row
  /// forward so subsequent offline views start from the online position.
  static Future<List<PinepodsEpisode>> enrichEpisodesWithBestPositions(
    BuildContext context,
    PinepodsService pinepodsService,
    List<PinepodsEpisode> episodes,
    int userId,
  ) async {
    final (:repository, :rowsById) = await _localRows(context);
    final pendingMap = await _pendingByEpisode(repository);

    final out = <PinepodsEpisode>[];
    for (final episode in episodes) {
      final pending = pendingMap[(episode.episodeId, episode.isYoutube)];
      if (pending != null) {
        final pos = pending.finished ? 0 : (pending.position ?? 0).round();
        out.add(episode.withListenDuration(pos, completed: pending.finished));
        continue;
      }

      final rows = rowsById[episode.episodeId];
      if (episode.completed) {
        if (rows != null && repository != null) {
          for (final r in rows) {
            if (!r.played || r.position != 0) {
              r.played = true;
              r.position = 0;
              await repository.saveEpisode(r);
            }
          }
        }
        out.add(episode);
        continue;
      }

      var localPosition = 0.0;
      if (rows != null) {
        for (final r in rows) {
          if (r.played) continue;
          final sec = r.position / 1000.0;
          if (sec > localPosition) localPosition = sec;
        }
      }

      final serverPosition = episode.listenDuration?.toDouble() ?? 0.0;
      if (rows != null && repository != null && serverPosition > localPosition) {
        final targetMs = (serverPosition * 1000).round();
        for (final r in rows) {
          if (r.position < targetMs || r.played != episode.completed) {
            r.position = targetMs;
            r.played = episode.completed;
            await repository.saveEpisode(r);
          }
        }
      }

      if (localPosition > serverPosition) {
        out.add(episode.withListenDuration(localPosition.round()));
      } else {
        out.add(episode);
      }
    }
    return out;
  }
}
