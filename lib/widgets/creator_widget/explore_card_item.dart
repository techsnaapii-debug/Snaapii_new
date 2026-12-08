import 'package:flutter/material.dart';
import '../../services/home_api.dart';

class ExploreCardItem extends StatelessWidget {
  final Map<String, dynamic> cardData;
  final VoidCallback onTap;

  const ExploreCardItem({
    super.key,
    required this.cardData,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final name = cardData['campaign_name']?.toString().trim();
    final title = name == null || name.isEmpty ? 'Campaign' : name;
    final category = cardData['influencer_category']?.toString() ?? '—';
    final followers = cardData['minimum_followers']?.toString() ?? '0';
    final reel = cardData['reels']?.toString() ?? '0';
    final story = cardData['stories']?.toString() ?? '0';
    final post = cardData['posts']?.toString() ?? '0';
    final imageUrl = HomeApi.campaignImageUrl(cardData['campaign_image']);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF9E8EFE).withValues(alpha: 0.25),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                Positioned.fill(
                  child: imageUrl == null
                      ? _imageFallback()
                      : Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _imageFallback(),
                        ),
                ),
                Positioned(
                  top: 14,
                  right: 14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Campaign',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.7),
                          Colors.black.withValues(alpha: 0.95),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Category : $category',
                                maxLines: 1,
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white70,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                '|',
                                style: TextStyle(
                                  fontSize: 22,
                                  color: Colors.white54,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.person,
                              size: 18,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              followers,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.movie_outlined,
                                size: 17,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Reel $reel',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 8),
                                child: Text(
                                  '|',
                                  style: TextStyle(
                                    fontSize: 22,
                                    color: Colors.white54,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.play_circle_outline,
                                size: 17,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Story $story',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 8),
                                child: Text(
                                  '|',
                                  style: TextStyle(
                                    fontSize: 22,
                                    color: Colors.white54,
                                  ),
                                ),
                              ),
                              Image.asset(
                                'assets/images/instagram_icon.png',
                                width: 17,
                                height: 17,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Post $post',
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _imageFallback() => Container(
    color: const Color(0xFFDCD6CD),
    child: const Center(
      child: Icon(Icons.campaign_outlined, size: 80, color: Colors.white54),
    ),
  );
}
