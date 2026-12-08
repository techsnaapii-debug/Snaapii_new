import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:snaapii/widgets/app_back_icon.dart';

class VideoPlayerScreen extends StatefulWidget {
  final String title;
  final String duration;
  final Widget previewWidget;
  final String? videoAssetPath;
  final String? videoUrl;

  const VideoPlayerScreen({
    super.key,
    required this.title,
    required this.duration,
    required this.previewWidget,
    this.videoAssetPath,
    this.videoUrl,
  });

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  bool _isPlaying = true;
  double _playbackProgress = 0.0;
  int _elapsedSeconds = 0;
  int _totalSeconds = 0;
  Timer? _playbackTimer;

  VideoPlayerController? _videoController;
  bool _isControllerInitialized = false;
  bool _videoFailed = false;

  @override
  void initState() {
    super.initState();
    _parseTotalSeconds();

    if (widget.videoAssetPath != null || widget.videoUrl != null) {
      _videoController = widget.videoUrl != null
          ? VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl!))
          : VideoPlayerController.asset(widget.videoAssetPath!);
      _videoController!
        ..initialize()
            .then((_) {
              if (!mounted) return;
              setState(() {
                _isControllerInitialized = true;
              });
              if (_isPlaying) {
                _videoController?.play();
              }
            })
            .catchError((_) {
              if (mounted) setState(() => _videoFailed = true);
            })
        ..setLooping(true);

      _videoController?.addListener(_onVideoControllerUpdate);
    } else {
      _startTimer();
    }
  }

  void _onVideoControllerUpdate() {
    if (_videoController == null || !_videoController!.value.isInitialized) {
      return;
    }
    setState(() {
      final pos = _videoController!.value.position;
      final dur = _videoController!.value.duration;
      if (dur.inMilliseconds > 0) {
        _playbackProgress = pos.inMilliseconds / dur.inMilliseconds;
        _elapsedSeconds = pos.inSeconds;
      }
    });
  }

  void _parseTotalSeconds() {
    final parts = widget.duration.split(':');
    if (parts.length == 2) {
      final minutes = int.tryParse(parts[0]) ?? 0;
      final seconds = int.tryParse(parts[1]) ?? 0;
      _totalSeconds = (minutes * 60) + seconds;
    } else {
      _totalSeconds = 15;
    }
  }

  void _startTimer() {
    _playbackTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_isPlaying) {
        setState(() {
          if (_elapsedSeconds < _totalSeconds) {
            _elapsedSeconds++;
            _playbackProgress = _elapsedSeconds / _totalSeconds;
          } else {
            _elapsedSeconds = 0;
            _playbackProgress = 0.0;
          }
        });
      }
    });
  }

  void _stopTimer() {
    _playbackTimer?.cancel();
  }

  @override
  void dispose() {
    _stopTimer();
    _videoController?.removeListener(_onVideoControllerUpdate);
    _videoController?.dispose();
    super.dispose();
  }

  void _togglePlayPause() {
    setState(() {
      _isPlaying = !_isPlaying;
      if (_videoController != null && _isControllerInitialized) {
        if (_isPlaying) {
          _videoController?.play();
        } else {
          _videoController?.pause();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.black,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: GestureDetector(
              onTap: _togglePlayPause,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      color: Colors.black,
                      child: ClipRect(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: 360,
                            height: 640,
                            child:
                                (widget.videoAssetPath != null ||
                                    widget.videoUrl != null)
                                ? (_isControllerInitialized
                                      ? AspectRatio(
                                          aspectRatio: _videoController!
                                              .value
                                              .aspectRatio,
                                          child: VideoPlayer(_videoController!),
                                        )
                                      : Container(
                                          color: Colors.black,
                                          alignment: Alignment.center,
                                          child: Text(
                                            _videoFailed
                                                ? 'Video could not be loaded.'
                                                : 'Loading video...',
                                            style: const TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ))
                                : Image.asset(
                                    'assets/images/reel_mockup.png',
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return widget.previewWidget;
                                    },
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 200,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.6),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),

                  Positioned(
                    top: 24,
                    left: 16,
                    child: SafeArea(
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          child: const AppBackIcon(color: Colors.white),
                        ),
                      ),
                    ),
                  ),

                  if (!_isPlaying)
                    const Positioned.fill(
                      child: Center(
                        child: CircleAvatar(
                          radius: 32,
                          backgroundColor: Colors.black45,
                          child: Icon(
                            Icons.play_arrow,
                            color: Colors.white,
                            size: 40,
                          ),
                        ),
                      ),
                    ),

                  Positioned(
                    left: 16,
                    bottom: 60,
                    right: 80,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.title,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'SNAAPII',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      color: Colors.black,
                      height: 50,
                      alignment: Alignment.topCenter,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          return Stack(
                            alignment: Alignment.centerLeft,
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                height: 4,
                                width: double.infinity,
                                color: Colors.white24,
                              ),
                              Container(
                                height: 4,
                                width: width * _playbackProgress,
                                color: const Color(0xFF3897F0),
                              ),
                              Positioned(
                                left: (width * _playbackProgress) - 5,
                                top: -3,
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: const BoxDecoration(
                                    color: Colors.red,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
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
}
