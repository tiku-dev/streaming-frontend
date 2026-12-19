import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../domain/models/category.dart';
import '../../../../domain/models/channel.dart';
import '../../../../providers/core_providers.dart';

class HomeState {
  const HomeState({
    this.categories = const [],
    this.countries = const [],
    this.selectedCategorySlug,
    this.selectedCountry,
    this.channels = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.currentPage = 1,
    this.errorMessage,
  });

  final List<ChannelCategory> categories;
  final List<String> countries;
  final String? selectedCategorySlug;
  final String? selectedCountry;
  final List<Channel> channels;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final int currentPage;
  final String? errorMessage;

  static const _sentinel = Object();

  HomeState copyWith({
    List<ChannelCategory>? categories,
    List<String>? countries,
    Object? selectedCategorySlug = _sentinel,
    Object? selectedCountry = _sentinel,
    List<Channel>? channels,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    int? currentPage,
    Object? errorMessage = _sentinel,
  }) {
    return HomeState(
      categories: categories ?? this.categories,
      countries: countries ?? this.countries,
      selectedCategorySlug: identical(selectedCategorySlug, _sentinel)
          ? this.selectedCategorySlug
          : selectedCategorySlug as String?,
      selectedCountry: identical(selectedCountry, _sentinel)
          ? this.selectedCountry
          : selectedCountry as String?,
      channels: channels ?? this.channels,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      currentPage: currentPage ?? this.currentPage,
      errorMessage: identical(errorMessage, _sentinel)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

class HomeViewModel extends Notifier<HomeState> {
  int _requestEpoch = 0;
  bool _hasStartedInitialLoad = false;

  @override
  HomeState build() {
    ref.watch(channelRepositoryProvider);
    _hasStartedInitialLoad = false;
    Future.microtask(() {
      if (!_hasStartedInitialLoad) {
        loadInitial();
      }
    });
    return const HomeState(isLoading: true);
  }

  Future<void> loadInitial() async {
    _hasStartedInitialLoad = true;
    final epoch = ++_requestEpoch;
    state = state.copyWith(isLoading: true, errorMessage: null);
    final repo = ref.read(channelRepositoryProvider);

    try {
      final results = await Future.wait([
        repo.getCategories(),
        repo.getCountries(),
        repo.getChannels(
          page: 1,
          categorySlug: state.selectedCategorySlug,
          country: state.selectedCountry,
        ),
      ]);
      if (epoch != _requestEpoch) return;

      final categories = results[0] as List<ChannelCategory>;
      final countries = results[1] as List<String>;
      final pageData = results[2] as dynamic;

      state = state.copyWith(
        categories: categories,
        countries: countries,
        channels: pageData.results as List<Channel>,
        hasMore: pageData.hasMore as bool,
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

  Future<void> selectCategory(String? slug) async {
    if (state.selectedCategorySlug == slug) return;
    state = state.copyWith(selectedCategorySlug: slug);
    await _reloadChannels();
  }

  Future<void> selectCountry(String? country) async {
    if (state.selectedCountry == country) return;
    state = state.copyWith(selectedCountry: country);
    await _reloadChannels();
  }

  Future<void> refresh() => loadInitial();

  Future<void> _reloadChannels() async {
    final epoch = ++_requestEpoch;
    state = state.copyWith(isLoading: true, errorMessage: null);
    final repo = ref.read(channelRepositoryProvider);

    try {
      final pageData = await repo.getChannels(
        page: 1,
        categorySlug: state.selectedCategorySlug,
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
        categorySlug: state.selectedCategorySlug,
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

final homeViewModelProvider = NotifierProvider<HomeViewModel, HomeState>(
  HomeViewModel.new,
);
