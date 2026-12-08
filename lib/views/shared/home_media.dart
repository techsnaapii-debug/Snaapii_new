import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../services/home_api.dart';
import '../brand/my_campaign/video_player_screen.dart';

String _duration(Object? seconds) {
  final total = int.tryParse(seconds?.toString() ?? '') ?? 0;
  return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
}

class TrendingAudioThumbnail extends StatelessWidget {
  const TrendingAudioThumbnail({super.key, required this.cover});

  final Object? cover;

  @override
  Widget build(BuildContext context) {
    final url = HomeApi.mediaImageUrl(cover);
    final host = url == null ? '' : Uri.tryParse(url)?.host.toLowerCase() ?? '';
    final isInstagramCdn =
        host.endsWith('.fbcdn.net') || host.endsWith('.cdninstagram.com');
    const placeholder = ColoredBox(
      color: Color(0xFFE9E3FF),
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          color: Color(0xFF6B4EFF),
          size: 22,
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox.square(
        dimension: 52,
        child: url == null
            ? placeholder
            : Image.network(
                url,
                headers: isInstagramCdn ? HomeApi.instagramImageHeaders : null,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                frameBuilder: (context, child, frame, sync) =>
                    sync || frame != null ? child : placeholder,
                errorBuilder: (context, error, stackTrace) => placeholder,
              ),
      ),
    );
  }
}

class HomeShortcuts extends StatelessWidget {
  const HomeShortcuts({super.key, required this.children});

  final List<HomeShortcut> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    physics: const BouncingScrollPhysics(),
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

class HomeShortcut extends StatelessWidget {
  const HomeShortcut(this.icon, this.label, {super.key, this.onTap});

  final String icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 86,
        child: Column(
          children: [
            Container(
              width: 84,
              height: 72,
              decoration: const BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/images/ai_bg.png'),
                  fit: BoxFit.contain,
                ),
              ),
              alignment: Alignment.center,
              child: Transform.translate(
                offset: const Offset(0, -4),
                child: Image.asset(
                  'assets/images/$icon',
                  width: 24,
                  height: 24,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class HomeBanners extends StatefulWidget {
  static const aspectRatio = 360 / 187;
  final List<Map<String, dynamic>> banners;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetry;

  const HomeBanners({
    super.key,
    required this.banners,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
  });

  @override
  State<HomeBanners> createState() => _HomeBannersState();
}

class _HomeBannersState extends State<HomeBanners> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final banners = widget.banners;
    if (banners.isEmpty) {
      if (widget.isLoading) {
        return const SizedBox(
          height: 110,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return _EmptyHomeCard(
        message: widget.errorMessage ?? 'No banners available yet.',
        onRetry: widget.errorMessage == null ? null : widget.onRetry,
      );
    }
    final activePage = _page.clamp(0, banners.length - 1);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: HomeBanners.aspectRatio,
            child: PageView.builder(
              itemCount: banners.length,
              onPageChanged: (page) => setState(() => _page = page),
              itemBuilder: (context, index) {
                final banner = banners[index];
                final url = HomeApi.mediaUrl(banner['image_path']);
                final headline = banner['headline']?.toString() ?? '';
                final subheadline = banner['subheadline']?.toString().trim();
                final label = [
                  if (headline.isNotEmpty) headline,
                  if (subheadline != null && subheadline.isNotEmpty)
                    subheadline,
                ].join('. ');
                final unavailable = ColoredBox(
                  color: const Color(0xFFF5F2F8),
                  child: Center(child: Text(headline)),
                );
                return ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Semantics(
                    label: label.isEmpty ? 'Banner' : label,
                    image: true,
                    child: url == null
                        ? unavailable
                        : Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => unavailable,
                          ),
                  ),
                );
              },
            ),
          ),
          if (banners.length > 1) ...[
            const SizedBox(height: 7),
            Semantics(
              label: 'Banner ${activePage + 1} of ${banners.length}',
              child: Wrap(
                alignment: WrapAlignment.center,
                runSpacing: 5,
                children: List.generate(
                  banners.length,
                  (index) => Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: index == activePage
                          ? const Color(0xFFA475EE)
                          : const Color(0xFFEFE4FC),
                    ),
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

class HomeVideos extends StatelessWidget {
  final String heading;
  final String? description;
  final List<Map<String, dynamic>> videos;
  final bool isLoading;
  final String? errorMessage;
  final String emptyMessage;
  final VoidCallback? onRetry;
  final VoidCallback? Function(int index)? onOpenVideo;
  const HomeVideos({
    super.key,
    required this.heading,
    required this.videos,
    this.description,
    this.isLoading = false,
    this.errorMessage,
    this.emptyMessage = 'No videos available yet.',
    this.onRetry,
    this.onOpenVideo,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            heading,
            style: TextStyle(
              fontFamily: description == null ? 'Poppins' : null,
              fontSize: 16,
              fontWeight: description == null
                  ? FontWeight.w600
                  : FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          if (isLoading)
            Container(
              height: 110,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFF9F8FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEBE8FC)),
              ),
              child: const CircularProgressIndicator(strokeWidth: 2),
            )
          else if (errorMessage != null)
            Container(
              height: 110,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFF9F8FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEBE8FC)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFF665D78)),
                    ),
                  ),
                  if (onRetry != null)
                    IconButton(
                      tooltip: 'Retry Growth Tips',
                      onPressed: onRetry,
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: Color(0xFF6B4EFF),
                      ),
                    ),
                ],
              ),
            )
          else if (videos.isEmpty)
            _EmptyHomeCard(message: emptyMessage, horizontalMargin: 0)
          else if (description case final subtitle?)
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: const Color(0xFFF5F2F8),
                border: Border.all(color: const Color(0xFFE8E5EB)),
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.only(top: 6, bottom: 15),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 7, right: 5),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            subtitle,
                            style: const TextStyle(fontSize: 10),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Play Growth Tips',
                          onPressed: _openVideo(
                            videos.indexWhere(
                              (video) =>
                                  HomeApi.mediaUrl(video['video_url']) != null,
                            ),
                          ),
                          icon: const Icon(
                            Icons.chevron_right,
                            color: Color(0xFFA475EE),
                            size: 24,
                          ),
                          constraints: const BoxConstraints.tightFor(
                            width: 28,
                            height: 28,
                          ),
                          padding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                  ),
                  _videoList(showDuration: true),
                ],
              ),
            )
          else
            _videoList(),
        ],
      ),
    );
  }

  VoidCallback? _openVideo(int index) {
    if (index < 0) return null;
    if (onOpenVideo case final open?) return open(index);
    final video = videos[index];
    final url = HomeApi.mediaUrl(video['video_url']);
    if (url == null) return null;
    return () => Get.to(
      () => VideoPlayerScreen(
        title: video['title']?.toString() ?? 'Video',
        duration: _duration(video['duration']),
        previewWidget: const SizedBox(),
        videoUrl: url,
      ),
    );
  }

  Widget _videoList({bool showDuration = false}) {
    return SizedBox(
      height: showDuration ? 215 : 180,
      child: ListView.separated(
        padding: showDuration
            ? const EdgeInsets.symmetric(horizontal: 7)
            : EdgeInsets.zero,
        scrollDirection: Axis.horizontal,
        itemCount: videos.length,
        separatorBuilder: (_, _) => SizedBox(width: showDuration ? 18 : 12),
        itemBuilder: (context, index) {
          final video = videos[index];
          final thumbnail = HomeApi.mediaImageUrl(video['thumbnail_url']);
          final title = video['title']?.toString() ?? 'Video';
          final duration = _duration(video['duration']);
          final onTap = _openVideo(index);
          return Semantics(
            label: showDuration ? title : null,
            button: onTap != null,
            child: GestureDetector(
              onTap: onTap,
              child: SizedBox(
                width: showDuration ? 138 : 128,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (thumbnail != null)
                        Image.network(
                          thumbnail,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const ColoredBox(color: Color(0xFFEBE8FC)),
                        )
                      else
                        const ColoredBox(color: Color(0xFFEBE8FC)),
                      if (showDuration)
                        Positioned(
                          left: 11,
                          bottom: 15,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black45,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.play_arrow_rounded,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    duration,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      else ...[
                        const Center(
                          child: Icon(
                            Icons.play_circle_fill,
                            color: Colors.white,
                            size: 36,
                          ),
                        ),
                        Positioned(
                          left: 8,
                          right: 8,
                          bottom: 8,
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              shadows: [
                                Shadow(color: Colors.black87, blurRadius: 6),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EmptyHomeCard extends StatelessWidget {
  final String message;
  final double horizontalMargin;
  final VoidCallback? onRetry;
  const _EmptyHomeCard({
    required this.message,
    this.horizontalMargin = 16,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) => Container(
    height: 110,
    margin: EdgeInsets.symmetric(horizontal: horizontalMargin),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0xFFF9F8FF),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFEBE8FC)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message, style: const TextStyle(color: Color(0xFF665D78))),
        if (onRetry != null)
          TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}
