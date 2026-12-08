import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:snaapii/widgets/app_back_icon.dart';

import '../../services/home_api.dart';

class GrowthTipsReelScreen extends StatefulWidget {
  final List<Map<String, dynamic>> videos;
  final int initialIndex;

  const GrowthTipsReelScreen({
    super.key,
    required this.videos,
    this.initialIndex = 0,
  });

  @override
  State<GrowthTipsReelScreen> createState() => _GrowthTipsReelScreenState();
}

class _GrowthTipsReelScreenState extends State<GrowthTipsReelScreen> {
  late PageController _pageController;
  int _currentIndex = 0;

  late final List<({int index, String url, String title})> _videos;

  @override
  void initState() {
    super.initState();
    _videos = [
      for (final (index, video) in widget.videos.indexed)
        if (HomeApi.mediaUrl(video['video_url']) case final url?)
          (
            index: index,
            url: url,
            title: video['title']?.toString() ?? 'Video',
          ),
    ];
    final selected = _videos.indexWhere(
      (video) => video.index == widget.initialIndex,
    );
    _currentIndex = selected < 0 ? 0 : selected;
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.black,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Stack(
              children: [
                // Vertical PageView for Reels
                if (_videos.isEmpty)
                  const Center(
                    child: Text(
                      'No Growth Tips videos available yet.',
                      style: TextStyle(color: Colors.white),
                    ),
                  )
                else
                  PageView.builder(
                    controller: _pageController,
                    scrollDirection: Axis.vertical,
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    itemCount: _videos.length,
                    onPageChanged: (index) {
                      setState(() {
                        _currentIndex = index;
                      });
                    },
                    itemBuilder: (context, index) {
                      return _ReelVideoItem(
                        key: ValueKey('video_$index'),
                        videoUrl: _videos[index].url,
                        title: _videos[index].title,
                        isActive: index == _currentIndex,
                      );
                    },
                  ),

                // Back Button
                Positioned(
                  top: 0,
                  left: 0,
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black.withValues(alpha: 0.4),
                          ),
                          child: const AppBackIcon(color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReelVideoItem extends StatefulWidget {
  final String videoUrl;
  final String title;
  final bool isActive;

  const _ReelVideoItem({
    super.key,
    required this.videoUrl,
    required this.title,
    required this.isActive,
  });

  @override
  State<_ReelVideoItem> createState() => _ReelVideoItemState();
}

class _ReelVideoItemState extends State<_ReelVideoItem> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _failed = false;
  bool _isPlaying = true;
  double _progress = 0.0;

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  Future<void> _initVideo() async {
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.videoUrl),
    );
    _controller = controller;
    controller.addListener(_onControllerUpdate);
    try {
      await controller.initialize();
      if (!mounted) return;
      await controller.setLooping(true);
      if (!mounted) return;
      setState(() => _isInitialized = true);
      if (widget.isActive && _isPlaying) await controller.play();
    } on PlatformException {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _onControllerUpdate() {
    if (_controller == null || !_controller!.value.isInitialized) return;
    if (mounted) {
      final pos = _controller!.value.position;
      final dur = _controller!.value.duration;
      if (dur.inMilliseconds > 0) {
        setState(() {
          _progress = (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0);
        });
      }
    }
  }

  @override
  void didUpdateWidget(covariant _ReelVideoItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isInitialized && oldWidget.isActive != widget.isActive) {
      if (widget.isActive) {
        if (_isPlaying) {
          _controller?.play();
        }
      } else {
        _controller?.pause();
      }
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onControllerUpdate);
    _controller?.dispose();
    super.dispose();
  }

  void _togglePlayPause() {
    setState(() {
      _isPlaying = !_isPlaying;
      if (!_isInitialized || !widget.isActive) return;
      if (_isPlaying) {
        _controller?.play();
      } else {
        _controller?.pause();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _togglePlayPause,
      behavior: HitTestBehavior.opaque,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Video Player
          if (_failed)
            const Center(
              child: Text(
                'Video could not be loaded.',
                style: TextStyle(color: Colors.white),
              ),
            )
          else if (_isInitialized && _controller != null)
            FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: _controller!.value.size.width,
                height: _controller!.value.size.height,
                child: VideoPlayer(_controller!),
              ),
            )
          else
            const Center(
              child: CircularProgressIndicator(
                color: Colors.white54,
                strokeWidth: 2,
              ),
            ),

          // Play/Pause Center Indicator
          if (!_isPlaying && _isInitialized && !_failed)
            Center(
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.5),
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 50,
                ),
              ),
            ),

          Positioned(
            left: 16,
            right: 20,
            bottom: 42,
            child: SafeArea(
              top: false,
              child: Text(
                widget.title,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
                ),
              ),
            ),
          ),

          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SizedBox(
              height: 2.5,
              child: LinearProgressIndicator(
                value: _progress,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
