import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../domain/models/paginated_channels.dart';
import '../../../../providers/core_providers.dart';
import '../../favorites/view_models/favorites_view_model.dart';
import '../../home/view_models/home_view_model.dart';
import '../../search/view_models/search_view_model.dart';

class ReportStreamState {
  const ReportStreamState({
    this.isSubmitting = false,
    this.reportedChannelIds = const {},
  });

  final bool isSubmitting;
  final Set<int> reportedChannelIds;

  bool hasReported(int channelId) => reportedChannelIds.contains(channelId);
}

/// Handles reporting broken streams to the DRF backend and syncing local lists.
class PlayerReportViewModel extends Notifier<ReportStreamState> {
  @override
  ReportStreamState build() => const ReportStreamState();

  Future<ReportStreamResult> submitReport({
    required int channelId,
    String reason = 'offline',
    String details = '',
  }) async {
    state = ReportStreamState(
      isSubmitting: true,
      reportedChannelIds: state.reportedChannelIds,
    );

    try {
      final repo = ref.read(channelRepositoryProvider);
      final result = await repo.reportBrokenStream(
        channelId: channelId,
        reason: reason,
        details: details,
      );

      if (!result.isOnline) {
        ref.read(homeViewModelProvider.notifier).removeChannelIfOffline(channelId);
        ref
            .read(searchViewModelProvider.notifier)
            .removeChannelIfOffline(channelId);
        await ref
            .read(favoritesViewModelProvider.notifier)
            .markChannelOffline(channelId);
      }

      state = ReportStreamState(
        isSubmitting: false,
        reportedChannelIds: {...state.reportedChannelIds, channelId},
      );
      return result;
    } catch (_) {
      state = ReportStreamState(
        isSubmitting: false,
        reportedChannelIds: state.reportedChannelIds,
      );
      rethrow;
    }
  }
}

final playerReportViewModelProvider =
    NotifierProvider<PlayerReportViewModel, ReportStreamState>(
  PlayerReportViewModel.new,
);
