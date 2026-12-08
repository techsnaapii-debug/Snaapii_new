import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class ChatVideoScreen extends StatefulWidget {
  const ChatVideoScreen({super.key, required this.url});

  final String url;

  @override
  State<ChatVideoScreen> createState() => _ChatVideoScreenState();
}

class _ChatVideoScreenState extends State<ChatVideoScreen> {
  late final VideoPlayerController _controller;
  late final Future<void> _playback;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _playback = _startPlayback();
  }

  Future<void> _startPlayback() async {
    await _controller.initialize();
    if (mounted) await _controller.play();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _time(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: SafeArea(
      child: Stack(
        fit: StackFit.expand,
        children: [
          FutureBuilder<void>(
            future: _playback,
            builder: (context, snapshot) => ValueListenableBuilder(
              valueListenable: _controller,
              builder: (context, value, _) {
                if (snapshot.hasError || value.hasError) {
                  return const Center(
                    child: Text(
                      'Could not play this video.',
                      style: TextStyle(color: Colors.white),
                    ),
                  );
                }
                if (!value.isInitialized) {
                  return const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  );
                }
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(
                      child: AspectRatio(
                        aspectRatio: value.aspectRatio,
                        child: VideoPlayer(_controller),
                      ),
                    ),
                    if (value.isBuffering)
                      const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: ColoredBox(
                        color: Colors.black54,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(4, 4, 16, 8),
                          child: Row(
                            children: [
                              IconButton(
                                color: Colors.white,
                                tooltip: value.isPlaying
                                    ? 'Pause video'
                                    : 'Play video',
                                icon: Icon(
                                  value.isPlaying
                                      ? Icons.pause
                                      : Icons.play_arrow,
                                ),
                                onPressed: value.isPlaying
                                    ? _controller.pause
                                    : _controller.play,
                              ),
                              Expanded(
                                child: VideoProgressIndicator(
                                  _controller,
                                  allowScrubbing: true,
                                  colors: const VideoProgressColors(
                                    playedColor: Color(0xFFBB93FF),
                                    backgroundColor: Colors.white38,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '${_time(value.position)} / ${_time(value.duration)}',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          PositionedDirectional(
            start: 12,
            top: 8,
            child: IconButton.filled(
              tooltip: 'Close video',
              style: IconButton.styleFrom(
                backgroundColor: const Color(0x99000000),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close),
            ),
          ),
        ],
      ),
    ),
  );
}
