import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../services/home_api.dart';

class CampaignSampleVideo extends StatelessWidget {
  const CampaignSampleVideo({super.key, this.file, this.url});

  final File? file;
  final Object? url;

  @override
  Widget build(BuildContext context) {
    final localFile = file;
    final remoteUrl = HomeApi.mediaUrl(url);
    if (localFile == null && remoteUrl == null) return const SizedBox.shrink();

    return TextButton.icon(
      icon: const Icon(Icons.play_circle_outline),
      label: const Text('Play sample video'),
      onPressed: () => showDialog<void>(
        context: context,
        builder: (_) => _SampleVideoDialog(file: localFile, url: remoteUrl),
      ),
    );
  }
}

class _SampleVideoDialog extends StatefulWidget {
  const _SampleVideoDialog({this.file, this.url});

  final File? file;
  final String? url;

  @override
  State<_SampleVideoDialog> createState() => _SampleVideoDialogState();
}

class _SampleVideoDialogState extends State<_SampleVideoDialog> {
  late final VideoPlayerController _controller;
  late final Future<void> _initialize;

  @override
  void initState() {
    super.initState();
    final file = widget.file;
    _controller = file == null
        ? VideoPlayerController.networkUrl(Uri.parse(widget.url!))
        : VideoPlayerController.file(file);
    _initialize = _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Sample video'),
      content: SizedBox(
        width: 360,
        child: FutureBuilder<void>(
          future: _initialize,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('Could not load the sample video.');
            }
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(
                heightFactor: 2,
                child: CircularProgressIndicator(),
              );
            }
            return ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: _controller,
              builder: (context, value, _) {
                if (value.hasError) {
                  return const Text('Could not play the sample video.');
                }
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * .48,
                      ),
                      child: AspectRatio(
                        aspectRatio: value.aspectRatio,
                        child: VideoPlayer(_controller),
                      ),
                    ),
                    IconButton(
                      tooltip: value.isPlaying ? 'Pause' : 'Play',
                      icon: Icon(
                        value.isPlaying ? Icons.pause : Icons.play_arrow,
                      ),
                      onPressed: value.isPlaying
                          ? _controller.pause
                          : _controller.play,
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
