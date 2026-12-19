import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../domain/models/sport_event.dart';
import '../../../../providers/core_providers.dart';

class SportsState {
  const SportsState({
    this.sports = const [],
    this.leagues = const [],
    this.selectedSport,
    this.selectedLeague,
    this.selectedStatus,
    this.searchQuery = '',
    this.events = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.isRefreshingSync = false,
    this.hasMore = false,
    this.currentPage = 1,
    this.errorMessage,
    this.syncWarning,
  });

  final List<String> sports;
  final List<String> leagues;
  final String? selectedSport;
  final String? selectedLeague;
  final String? selectedStatus;
  final String searchQuery;
  final List<SportEvent> events;
  final bool isLoading;
  final bool isLoadingMore;
  final bool isRefreshingSync;
  final bool hasMore;
  final int currentPage;
  final String? errorMessage;
  final String? syncWarning;

  static const _sentinel = Object();

  SportsState copyWith({
    List<String>? sports,
    List<String>? leagues,
    Object? selectedSport = _sentinel,
    Object? selectedLeague = _sentinel,
    Object? selectedStatus = _sentinel,
    String? searchQuery,
    List<SportEvent>? events,
    bool? isLoading,
    bool? isLoadingMore,
    bool? isRefreshingSync,
    bool? hasMore,
    int? currentPage,
    Object? errorMessage = _sentinel,
    Object? syncWarning = _sentinel,
  }) {
    return SportsState(
      sports: sports ?? this.sports,
      leagues: leagues ?? this.leagues,
      selectedSport: identical(selectedSport, _sentinel)
          ? this.selectedSport
          : selectedSport as String?,
      selectedLeague: identical(selectedLeague, _sentinel)
          ? this.selectedLeague
          : selectedLeague as String?,
      selectedStatus: identical(selectedStatus, _sentinel)
          ? this.selectedStatus
          : selectedStatus as String?,
      searchQuery: searchQuery ?? this.searchQuery,
      events: events ?? this.events,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isRefreshingSync: isRefreshingSync ?? this.isRefreshingSync,
      hasMore: hasMore ?? this.hasMore,
      currentPage: currentPage ?? this.currentPage,
      errorMessage: identical(errorMessage, _sentinel)
          ? this.errorMessage
          : errorMessage as String?,
      syncWarning: identical(syncWarning, _sentinel)
          ? this.syncWarning
          : syncWarning as String?,
    );
  }
}

class SportsViewModel extends Notifier<SportsState> {
  int _requestEpoch = 0;
  bool _hasStartedInitialLoad = false;
  Timer? _debounce;

  @override
  SportsState build() {
    ref.watch(channelRepositoryProvider);
    _hasStartedInitialLoad = false;
    ref.onDispose(() {
      _debounce?.cancel();
    });
    Future.microtask(() {
      if (!_hasStartedInitialLoad) {
        loadInitial();
      }
    });
    return const SportsState(isLoading: true);
  }

  Future<void> loadInitial({String? preserveWarning}) async {
    _hasStartedInitialLoad = true;
    final epoch = ++_requestEpoch;
    state = state.copyWith(isLoading: true, errorMessage: null);
    final repo = ref.read(channelRepositoryProvider);

    try {
      final results = await Future.wait([
        repo.getSportsFiltersInfo(windowHours: 24),
        repo.getSportEvents(
          page: 1,
          sport: state.selectedSport,
          league: state.selectedLeague,
          status: state.selectedStatus,
          search: state.searchQuery,
          windowHours: 24,
        ),
      ]);
      if (epoch != _requestEpoch) return;

      final filterInfo = results[0] as SportsFiltersInfo;
      final pageData = results[1] as PaginatedSportEvents;
      final effectiveWarning =
          (preserveWarning != null && preserveWarning.isNotEmpty)
              ? preserveWarning
              : (filterInfo.warning.isNotEmpty ? filterInfo.warning : null);

      state = state.copyWith(
        sports: filterInfo.sports,
        leagues: filterInfo.leagues,
        events: pageData.results,
        hasMore: pageData.hasMore,
        currentPage: 1,
        isLoading: false,
        errorMessage: null,
        syncWarning: effectiveWarning,
      );
    } on ApiException catch (e) {
      if (epoch != _requestEpoch) return;
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (e) {
      if (epoch != _requestEpoch) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<void> selectSport(String? sport) async {
    if (state.selectedSport == sport) return;
    state = state.copyWith(selectedSport: sport);
    await _reloadEvents();
  }

  Future<void> selectLeague(String? league) async {
    if (state.selectedLeague == league) return;
    state = state.copyWith(selectedLeague: league);
    await _reloadEvents();
  }

  Future<void> selectStatus(String? status) async {
    if (state.selectedStatus == status) return;
    state = state.copyWith(selectedStatus: status);
    await _reloadEvents();
  }

  void onSearchChanged(String query) {
    _debounce?.cancel();
    state = state.copyWith(searchQuery: query);
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _reloadEvents();
    });
  }

  Future<void> clearFilters() async {
    _debounce?.cancel();
    state = state.copyWith(
      selectedSport: null,
      selectedLeague: null,
      selectedStatus: null,
      searchQuery: '',
    );
    await _reloadEvents();
  }

  Future<void> refresh() async {
    if (state.isRefreshingSync) return;
    state = state.copyWith(isRefreshingSync: true, syncWarning: null);
    final repo = ref.read(channelRepositoryProvider);

    String? warning;
    try {
      final syncRes = await repo.syncSportsEvents(windowHours: 24);
      if (syncRes.warning.isNotEmpty) {
        warning = syncRes.warning;
      }
    } on ApiException catch (e) {
      warning = e.message;
    } catch (e) {
      warning = e.toString();
    } finally {
      state = state.copyWith(isRefreshingSync: false);
    }

    await loadInitial(preserveWarning: warning);
  }

  Future<void> _reloadEvents() async {
    final epoch = ++_requestEpoch;
    state = state.copyWith(isLoading: true, errorMessage: null);
    final repo = ref.read(channelRepositoryProvider);

    try {
      final pageData = await repo.getSportEvents(
        page: 1,
        sport: state.selectedSport,
        league: state.selectedLeague,
        status: state.selectedStatus,
        search: state.searchQuery,
        windowHours: 24,
      );
      if (epoch != _requestEpoch) return;

      state = state.copyWith(
        events: pageData.results,
        hasMore: pageData.hasMore,
        currentPage: 1,
        isLoading: false,
        errorMessage: null,
      );
    } on ApiException catch (e) {
      if (epoch != _requestEpoch) return;
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (e) {
      if (epoch != _requestEpoch) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    final epoch = _requestEpoch;
    final nextPage = state.currentPage + 1;
    state = state.copyWith(isLoadingMore: true);
    final repo = ref.read(channelRepositoryProvider);

    try {
      final pageData = await repo.getSportEvents(
        page: nextPage,
        sport: state.selectedSport,
        league: state.selectedLeague,
        status: state.selectedStatus,
        search: state.searchQuery,
        windowHours: 24,
      );
      if (epoch != _requestEpoch) return;

      state = state.copyWith(
        events: [...state.events, ...pageData.results],
        hasMore: pageData.hasMore,
        currentPage: nextPage,
        isLoadingMore: false,
      );
    } catch (_) {
      if (epoch != _requestEpoch) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }
}

final sportsViewModelProvider = NotifierProvider<SportsViewModel, SportsState>(
  SportsViewModel.new,
);
