import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../domain/models/channel.dart';
import '../../../../domain/models/sport_event.dart';
import '../../favorites/view_models/favorites_view_model.dart';
import '../view_models/player_view_model.dart';

/// Full-featured live HLS video player with wake-lock, fullscreen, and reporting.
class PlayerView extends ConsumerStatefulWidget {
  const PlayerView({
    super.key,
    required this.channel,
    this.eventTitle,
    this.alternateChannels = const [],
  });

  final Channel channel;
  final String? eventTitle;
  final List<EventChannelOption> alternateChannels;

  @override
  ConsumerState<PlayerView> createState() => _PlayerViewState();
}

class _PlayerViewState extends ConsumerState<PlayerView> {
  late Channel _activeChannel;
  late final Player _player = Player();
  late final VideoController _controller = VideoController(_player);

  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Timer? _hideControlsTimer;

  bool _isPlaying = false;
  bool _isBuffering = true;
  double _volume = 100.0;
  double _lastNonZeroVolume = 100.0;
  bool _isFullscreen = false;
  bool _showControls = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _activeChannel = widget.channel;
    _enableWakelock();
    _listenToPlayerStreams();
    _openStream();
  }

  Future<void> _enableWakelock() async {
    try {
      await WakelockPlus.enable();
    } catch (_) {
      // Ignore if running in an environment without wakelock platform support.
    }
  }

  Future<void> _disableWakelock() async {
    try {
      await WakelockPlus.disable();
    } catch (_) {
      // Ignore platform exceptions during teardown.
    }
  }

  void _listenToPlayerStreams() {
    _subscriptions.add(
      _player.stream.playing.listen((playing) {
        if (!mounted) return;
        setState(() {
          _isPlaying = playing;
          if (playing) {
            _errorMessage = null;
          }
        });
        if (playing) {
          _scheduleControlsAutoHide();
        }
      }),
    );

    _subscriptions.add(
      _player.stream.buffering.listen((buffering) {
        if (!mounted) return;
        setState(() {
          _isBuffering = buffering;
        });
      }),
    );

    _subscriptions.add(
      _player.stream.volume.listen((volume) {
        if (!mounted) return;
        setState(() {
          _volume = volume;
          if (volume > 0) {
            _lastNonZeroVolume = volume;
          }
        });
      }),
    );

    _subscriptions.add(
      _player.stream.error.listen((error) {
        if (!mounted) return;
        final trimmed = error.trim();
        if (trimmed.isEmpty) return;
        setState(() {
          _isBuffering = false;
          _errorMessage = trimmed;
          _showControls = true;
        });
      }),
    );
  }

  Future<void> _openStream() async {
    setState(() {
      _errorMessage = null;
      _isBuffering = true;
      _showControls = true;
    });

    final headers = _activeChannel.httpHeaders.isNotEmpty
        ? _activeChannel.httpHeaders
        : null;

    try {
      await _player.open(
        Media(_activeChannel.streamUrl, httpHeaders: headers),
        play: true,
      );
      _scheduleControlsAutoHide();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isBuffering = false;
        _errorMessage = e.toString();
      });
    }
  }

  void _scheduleControlsAutoHide() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      if (_isPlaying && _errorMessage == null) {
        setState(() {
          _showControls = false;
        });
      }
    });
  }

  void _toggleControlsVisibility() {
    setState(() {
      _showControls = !_showControls;
    });
    if (_showControls) {
      _scheduleControlsAutoHide();
    }
  }

  Future<void> _toggleFullscreen() async {
    final next = !_isFullscreen;
    setState(() {
      _isFullscreen = next;
      _showControls = true;
    });

    if (next) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      await SystemChrome.setPreferredOrientations([]);
    }
    _scheduleControlsAutoHide();
  }

  Future<void> _toggleMute() async {
    if (_volume > 0) {
      await _player.setVolume(0.0);
    } else {
      await _player.setVolume(_lastNonZeroVolume > 0 ? _lastNonZeroVolume : 100);
    }
    _scheduleControlsAutoHide();
  }

  Future<void> _switchChannel(Channel nextChannel) async {
    if (nextChannel.id == _activeChannel.id) return;
    setState(() {
      _activeChannel = nextChannel;
    });
    await _openStream();
  }

  Future<void> _openSwitchChannelSheet() async {
    if (widget.alternateChannels.length <= 1) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.eventTitle != null && widget.eventTitle!.isNotEmpty)
                  Text(
                    widget.eventTitle!,
                    style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                          color: AppTheme.accent,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                const SizedBox(height: 4),
                Text(
                  'Switch Broadcast Channel (${widget.alternateChannels.length})',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: widget.alternateChannels.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final option = widget.alternateChannels[index];
                      final ch = option.channel;
                      final isSelected = ch.id == _activeChannel.id;
                      return ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isSelected
                                ? AppTheme.accent
                                : AppTheme.border,
                          ),
                        ),
                        tileColor: AppTheme.surfaceElevated,
                        leading: Icon(
                          isSelected
                              ? Icons.play_circle_filled_rounded
                              : Icons.live_tv_rounded,
                          color: isSelected
                              ? AppTheme.accent
                              : AppTheme.textSecondary,
                        ),
                        title: Text(
                          ch.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          option.isEventStream
                              ? 'Match Stream'
                              : 'Live Broadcaster',
                          style: const TextStyle(
                            color: Color(0xFF4ADE80),
                            fontSize: 12,
                          ),
                        ),
                        trailing: isSelected
                            ? const Text(
                                'Watching',
                                style: TextStyle(
                                  color: AppTheme.accent,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              )
                            : const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _switchChannel(ch);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openReportSheet() async {
    final reportState = ref.read(playerReportViewModelProvider);
    if (reportState.hasReported(_activeChannel.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You already reported this stream in this session.'),
        ),
      );
      return;
    }

    String selectedReason = 'offline';
    final detailsController = TextEditingController();

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Report Broken Stream',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Let the server know if "${_activeChannel.name}" is dead or unplayable.',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedReason,
                    decoration: const InputDecoration(labelText: 'Issue'),
                    items: const [
                      DropdownMenuItem(
                        value: 'offline',
                        child: Text('Stream Offline'),
                      ),
                      DropdownMenuItem(
                        value: 'buffering',
                        child: Text('Infinite Buffering'),
                      ),
                      DropdownMenuItem(
                        value: 'wrong_channel',
                        child: Text('Wrong Channel'),
                      ),
                      DropdownMenuItem(
                        value: 'other',
                        child: Text('Other'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setModalState(() => selectedReason = val);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: detailsController,
                    maxLength: 255,
                    decoration: const InputDecoration(
                      labelText: 'Optional details',
                      hintText: 'e.g. Geo-blocked or freezes after 5 seconds',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: const Text('Submit Report'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    final details = detailsController.text.trim();
    detailsController.dispose();

    if (confirmed != true || !mounted) return;

    try {
      final result = await ref
          .read(playerReportViewModelProvider.notifier)
          .submitReport(
            channelId: _activeChannel.id,
            reason: selectedReason,
            details: details,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to submit report: $e')),
      );
    }
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([]);
    _disableWakelock();
    _player.dispose();
    super.dispose();
  }

  EventChannelOption? get _activeOption {
    for (final opt in widget.alternateChannels) {
      if (opt.channel.id == _activeChannel.id) {
        return opt;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final activeOpt = _activeOption;
    final canFavorite = activeOpt?.canFavorite ?? true;
    final canReport = activeOpt?.canReport ?? true;
    final favorites = ref.watch(favoritesViewModelProvider);
    final isFavorite = canFavorite && favorites.any((c) => c.id == _activeChannel.id);
    final reportState = ref.watch(playerReportViewModelProvider);
    final hasReported = canReport && reportState.hasReported(_activeChannel.id);

    final videoViewport = _VideoViewport(
      channelName: _activeChannel.name,
      controller: _controller,
      isPlaying: _isPlaying,
      isBuffering: _isBuffering,
      volume: _volume,
      isFullscreen: _isFullscreen,
      showControls: _showControls,
      errorMessage: _errorMessage,
      canReport: canReport,
      hasReported: hasReported,
      isSubmittingReport: reportState.isSubmitting,
      onToggleControls: _toggleControlsVisibility,
      onBack: () {
        if (_isFullscreen) {
          _toggleFullscreen();
        } else {
          Navigator.of(context).pop();
        }
      },
      onPlayPause: () {
        _player.playOrPause();
        _scheduleControlsAutoHide();
      },
      onToggleMute: _toggleMute,
      onVolumeChanged: (value) {
        _player.setVolume(value);
        _scheduleControlsAutoHide();
      },
      onToggleFullscreen: _toggleFullscreen,
      onRetry: _openStream,
      onReport: _openReportSheet,
    );

    return PopScope(
      canPop: !_isFullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isFullscreen) {
          _toggleFullscreen();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: _isFullscreen
            ? SizedBox.expand(child: videoViewport)
            : SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AspectRatio(
                      aspectRatio: 16 / 9,
                      child: videoViewport,
                    ),
                    Expanded(
                      child: Container(
                        color: AppTheme.background,
                        child: ListView(
                          padding: const EdgeInsets.all(20),
                          children: [
                            _ChannelInfoSection(
                              channel: _activeChannel,
                              eventTitle: widget.eventTitle,
                              alternateChannelsCount:
                                  widget.alternateChannels.length,
                              canFavorite: canFavorite,
                              canReport: canReport,
                              isFavorite: isFavorite,
                              hasReported: hasReported,
                              isSubmittingReport: reportState.isSubmitting,
                              onToggleFavorite: () => ref
                                  .read(favoritesViewModelProvider.notifier)
                                  .toggleFavorite(_activeChannel),
                              onReportBroken: _openReportSheet,
                              onRetryStream: _openStream,
                              onSwitchChannel:
                                  widget.alternateChannels.length > 1
                                      ? _openSwitchChannelSheet
                                      : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _VideoViewport extends StatelessWidget {
  const _VideoViewport({
    required this.channelName,
    required this.controller,
    required this.isPlaying,
    required this.isBuffering,
    required this.volume,
    required this.isFullscreen,
    required this.showControls,
    required this.errorMessage,
    this.canReport = true,
    required this.hasReported,
    required this.isSubmittingReport,
    required this.onToggleControls,
    required this.onBack,
    required this.onPlayPause,
    required this.onToggleMute,
    required this.onVolumeChanged,
    required this.onToggleFullscreen,
    required this.onRetry,
    required this.onReport,
  });

  final String channelName;
  final VideoController controller;
  final bool isPlaying;
  final bool isBuffering;
  final double volume;
  final bool isFullscreen;
  final bool showControls;
  final String? errorMessage;
  final bool canReport;
  final bool hasReported;
  final bool isSubmittingReport;
  final VoidCallback onToggleControls;
  final VoidCallback onBack;
  final VoidCallback onPlayPause;
  final VoidCallback onToggleMute;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onRetry;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onToggleControls,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(color: Colors.black),
          Video(
            controller: controller,
            controls: NoVideoControls,
            wakelock: true,
          ),
          if (errorMessage != null)
            _StreamErrorOverlay(
              canReport: canReport,
              hasReported: hasReported,
              isSubmittingReport: isSubmittingReport,
              onRetry: onRetry,
              onReport: onReport,
              onBack: onBack,
            )
          else ...[
            if (isBuffering)
              const Center(
                child: CircularProgressIndicator(color: AppTheme.accent),
              ),
            AnimatedOpacity(
              opacity: showControls ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 220),
              child: IgnorePointer(
                ignoring: !showControls,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xB3000000),
                        Color(0x1A000000),
                        Color(0xCC000000),
                      ],
                    ),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              onPressed: onBack,
                              icon: const Icon(
                                Icons.arrow_back_rounded,
                                color: Colors.white,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                channelName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.accent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'LIVE',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (canReport)
                              IconButton(
                                tooltip: 'Report Broken Stream',
                                onPressed:
                                    isSubmittingReport ? null : onReport,
                                icon: Icon(
                                  Icons.flag_outlined,
                                  color: hasReported
                                      ? AppTheme.textSecondary
                                      : Colors.white,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (!isBuffering)
                        IconButton(
                          iconSize: 52,
                          onPressed: onPlayPause,
                          icon: Icon(
                            isPlaying
                                ? Icons.pause_circle_filled_rounded
                                : Icons.play_circle_filled_rounded,
                            color: Colors.white,
                          ),
                        ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 8, 6),
                        child: Row(
                          children: [
                            IconButton(
                              onPressed: onPlayPause,
                              icon: Icon(
                                isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                              ),
                            ),
                            IconButton(
                              onPressed: onToggleMute,
                              icon: Icon(
                                volume <= 0
                                    ? Icons.volume_off_rounded
                                    : Icons.volume_up_rounded,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(
                              width: 110,
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  trackHeight: 2.5,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 6,
                                  ),
                                ),
                                child: Slider(
                                  value: volume.clamp(0.0, 100.0),
                                  min: 0.0,
                                  max: 100.0,
                                  activeColor: AppTheme.accent,
                                  inactiveColor: Colors.white30,
                                  onChanged: onVolumeChanged,
                                ),
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: isFullscreen
                                  ? 'Exit Fullscreen'
                                  : 'Fullscreen',
                              onPressed: onToggleFullscreen,
                              icon: Icon(
                                isFullscreen
                                    ? Icons.fullscreen_exit_rounded
                                    : Icons.fullscreen_rounded,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StreamErrorOverlay extends StatelessWidget {
  const _StreamErrorOverlay({
    this.canReport = true,
    required this.hasReported,
    required this.isSubmittingReport,
    required this.onRetry,
    required this.onReport,
    required this.onBack,
  });

  final bool canReport;
  final bool hasReported;
  final bool isSubmittingReport;
  final VoidCallback onRetry;
  final VoidCallback onReport;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xD90B0E14),
      padding: const EdgeInsets.all(20),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            child: IconButton(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            ),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.signal_wifi_bad_rounded,
                  color: AppTheme.accent,
                  size: 40,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Stream offline — try another channel',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Retry'),
                    ),
                    if (canReport)
                      OutlinedButton.icon(
                        onPressed:
                            (hasReported || isSubmittingReport) ? null : onReport,
                        icon: const Icon(Icons.flag_outlined, size: 18),
                        label: Text(hasReported ? 'Reported' : 'Report Broken'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChannelInfoSection extends StatelessWidget {
  const _ChannelInfoSection({
    required this.channel,
    this.eventTitle,
    this.alternateChannelsCount = 0,
    this.canFavorite = true,
    this.canReport = true,
    required this.isFavorite,
    required this.hasReported,
    required this.isSubmittingReport,
    required this.onToggleFavorite,
    required this.onReportBroken,
    required this.onRetryStream,
    this.onSwitchChannel,
  });

  final Channel channel;
  final String? eventTitle;
  final int alternateChannelsCount;
  final bool canFavorite;
  final bool canReport;
  final bool isFavorite;
  final bool hasReported;
  final bool isSubmittingReport;
  final VoidCallback onToggleFavorite;
  final VoidCallback onReportBroken;
  final VoidCallback onRetryStream;
  final VoidCallback? onSwitchChannel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eventTitle != null && eventTitle!.isNotEmpty) ...[
          Row(
            children: [
              const Icon(
                Icons.sports_soccer_rounded,
                size: 16,
                color: AppTheme.accent,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  eventTitle!,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppTheme.accent,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppTheme.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: channel.logoUrl.isEmpty
                  ? const Icon(Icons.live_tv_rounded,
                      color: AppTheme.textSecondary)
                  : CachedNetworkImage(
                      imageUrl: channel.logoUrl,
                      fit: BoxFit.contain,
                      errorWidget: (_, _, _) => const Icon(
                        Icons.live_tv_rounded,
                        color: AppTheme.textSecondary,
                      ),
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    channel.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (channel.category != null)
                        _InfoChip(label: channel.category!.name),
                      if (channel.country.isNotEmpty)
                        _InfoChip(label: channel.country),
                      if (channel.language.isNotEmpty)
                        _InfoChip(label: channel.language),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            if (onSwitchChannel != null)
              FilledButton.icon(
                onPressed: onSwitchChannel,
                icon: const Icon(Icons.swap_horiz_rounded),
                label: Text('Switch Channel ($alternateChannelsCount)'),
              ),
            if (canFavorite)
              FilledButton.tonalIcon(
                onPressed: onToggleFavorite,
                icon: Icon(
                  isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: isFavorite ? AppTheme.accent : null,
                ),
                label: Text(isFavorite ? 'Saved in Favorites' : 'Add Favorite'),
              ),
            OutlinedButton.icon(
              onPressed: onRetryStream,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reload Stream'),
            ),
            if (canReport)
              OutlinedButton.icon(
                onPressed:
                    (hasReported || isSubmittingReport) ? null : onReportBroken,
                icon: const Icon(Icons.flag_outlined),
                label: Text(
                  hasReported
                      ? 'Broken Stream Reported'
                      : 'Report Broken Stream',
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.border),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppTheme.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
