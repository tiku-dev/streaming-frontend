import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../domain/models/channel.dart';
import '../../../../providers/core_providers.dart';

class SearchState {
  const SearchState({
    this.query = '',
    this.selectedCountry,
    this.channels = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.currentPage = 1,
    this.hasSearched = false,
    this.errorMessage,
  });

  final String query;
  final String? selectedCountry;
  final List<Channel> channels;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final int currentPage;
  final bool hasSearched;
  final String? errorMessage;

  static const _sentinel = Object();

  SearchState copyWith({
    String? query,
    Object? selectedCountry = _sentinel,
    List<Channel>? channels,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    int? currentPage,
    bool? hasSearched,
    Object? errorMessage = _sentinel,
  }) {
    return SearchState(
      query: query ?? this.query,
      selectedCountry: identical(selectedCountry, _sentinel)
          ? this.selectedCountry
          : selectedCountry as String?,
      channels: channels ?? this.channels,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      currentPage: currentPage ?? this.currentPage,
      hasSearched: hasSearched ?? this.hasSearched,
      errorMessage: identical(errorMessage, _sentinel)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

class SearchViewModel extends Notifier<SearchState> {
  Timer? _debounce;
  int _requestEpoch = 0;

  @override
  SearchState build() {
    ref.watch(channelRepositoryProvider);
    ref.onDispose(() {
      _debounce?.cancel();
    });
    return const SearchState();
  }

  void onQueryChanged(String value) {
    _debounce?.cancel();
    state = state.copyWith(query: value);

    if (value.trim().isEmpty && state.selectedCountry == null) {
      _requestEpoch++;
      state = state.copyWith(
        channels: const [],
        isLoading: false,
        hasMore: false,
        hasSearched: false,
        errorMessage: null,
      );
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 350), () {
      _executeSearch();
    });
  }

  Future<void> selectCountry(String? country) async {
    _debounce?.cancel();
    state = state.copyWith(selectedCountry: country);
    if (state.query.trim().isEmpty && country == null) {
      state = state.copyWith(
        channels: const [],
        hasMore: false,
        hasSearched: false,
        errorMessage: null,
      );
      return;
    }
    await _executeSearch();
  }

  Future<void> retry() => _executeSearch();

  void clear() {
    _debounce?.cancel();
    _requestEpoch++;
    state = const SearchState();
  }

  Future<void> _executeSearch() async {
    final epoch = ++_requestEpoch;
    state = state.copyWith(
      isLoading: true,
      hasSearched: true,
      errorMessage: null,
    );
    final repo = ref.read(channelRepositoryProvider);

    try {
      final pageData = await repo.getChannels(
        page: 1,
        search: state.query,
        country: state.selectedCountry,
      );
      if (epoch != _requestEpoch) return;

      state = state.copyWith(
        channels: pageData.results,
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
      final pageData = await repo.getChannels(
        page: nextPage,
        search: state.query,
        country: state.selectedCountry,
      );
      if (epoch != _requestEpoch) return;

      state = state.copyWith(
        channels: [...state.channels, ...pageData.results],
        hasMore: pageData.hasMore,
        currentPage: nextPage,
        isLoadingMore: false,
      );
    } catch (_) {
      if (epoch != _requestEpoch) return;
      state = state.copyWith(isLoadingMore: false);
    }
  }

  void removeChannelIfOffline(int channelId) {
    state = state.copyWith(
      channels: state.channels.where((c) => c.id != channelId).toList(),
    );
  }
}

final searchViewModelProvider = NotifierProvider<SearchViewModel, SearchState>(
  SearchViewModel.new,
);
