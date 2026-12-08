import 'package:flutter/material.dart';

import '../services/home_api.dart';

class ChatAvatar extends StatelessWidget {
  const ChatAvatar({
    super.key,
    required this.label,
    required this.photos,
    this.size = 50,
  });

  final String label;
  final Iterable<String?> photos;
  final double size;

  static Iterable<String?> brandPhotos(Map? data) sync* {
    yield HomeApi.mediaImageUrl(data?['brand_logo_url']);
    yield HomeApi.mediaImageUrl(data?['brand_logo']);
    final brand = data?['brand'];
    if (brand is Map) yield* brandProfilePhotos(brand);
    yield HomeApi.mediaImageUrl(data?['brand_profile_picture_url']);
    yield HomeApi.mediaImageUrl(data?['brand_profile_image_url']);
    yield HomeApi.mediaImageUrl(data?['brand_avatar_url']);
  }

  static Iterable<String?> brandProfilePhotos(Map? profile) sync* {
    yield HomeApi.mediaImageUrl(profile?['brand_logo_url']);
    yield HomeApi.mediaImageUrl(profile?['brand_logo']);
    yield HomeApi.mediaImageUrl(profile?['logo_url']);
    yield* creatorPhotos(profile);
  }

  static Iterable<String?> creatorPhotos(Map? profile) sync* {
    yield HomeApi.mediaImageUrl(profile?['profile_picture_url']);
    yield HomeApi.mediaImageUrl(profile?['profile_image_url']);
    yield HomeApi.mediaImageUrl(profile?['profile_image']);
    yield HomeApi.mediaImageUrl(profile?['avatar_url']);
  }

  static Iterable<String?> dealCreatorPhotos(Map deal) sync* {
    yield HomeApi.mediaImageUrl(deal['creator_profile_picture_url']);
    yield HomeApi.mediaImageUrl(deal['creator_profile_image_url']);
    yield HomeApi.mediaImageUrl(deal['creator_avatar_url']);
    final creator = deal['creator'];
    if (creator is Map) yield* creatorPhotos(creator);
  }

  @override
  Widget build(BuildContext context) {
    final urls = photos.whereType<String>().toSet().toList();
    final name = label.trim();
    final placeholder = ColoredBox(
      color: const Color(0xFFE9DCFD),
      child: Center(
        child: Text(
          name.isEmpty ? '?' : name.characters.first.toUpperCase(),
          style: const TextStyle(
            color: Color(0xFF7446BB),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );

    Widget photoAt(int index) => index == urls.length
        ? placeholder
        : Image.network(
            urls[index],
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            frameBuilder: (_, child, frame, synchronous) =>
                frame != null || synchronous ? child : placeholder,
            errorBuilder: (_, _, _) => photoAt(index + 1),
          );

    return ClipOval(
      child: SizedBox.square(dimension: size, child: photoAt(0)),
    );
  }
}
