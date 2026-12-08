import 'package:flutter/material.dart';

import '../../../services/home_api.dart';

class AppliedCampaignCard extends StatelessWidget {
  const AppliedCampaignCard({
    super.key,
    required this.campaign,
    required this.title,
    required this.onTap,
  });

  final Map<String, dynamic> campaign;
  final String title;
  final VoidCallback onTap;

  String _deadline() {
    final raw = DateTime.tryParse(campaign['deadline']?.toString() ?? '');
    if (raw == null) return '';
    final now = DateTime.now();
    final days = DateTime.utc(
      raw.year,
      raw.month,
      raw.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
    return switch (days) {
      < 0 => 'Ended',
      0 => 'Ends Today',
      1 => 'Ends Tomorrow',
      _ => 'Ends in $days days',
    };
  }

  @override
  Widget build(BuildContext context) {
    final image = HomeApi.campaignImageUrl(campaign['campaign_image']);
    final applied = int.tryParse(
      (campaign['applications_count'] ??
                  campaign['application_count'] ??
                  campaign['applied_count'])
              ?.toString() ??
          '',
    );
    final deadline = _deadline();
    final status = switch (campaign['application_status']) {
      'approved' => 'Selected',
      'completed' => 'Complete',
      'rejected' => 'Rejected',
      'pending' => 'Pending',
      _ => campaign['has_application'] == true ? 'Applied' : 'Saved',
    };
    final outlined = status == 'Selected' || status == 'Complete';
    final media =
        [
              ('reels', 'Reel', Icons.movie_creation_outlined),
              ('stories', 'Story', Icons.play_circle_outline),
              ('posts', 'Post', Icons.camera_alt_outlined),
            ]
            .where(
              (item) =>
                  (int.tryParse(campaign[item.$1]?.toString() ?? '') ?? 0) > 0,
            )
            .toList();
    const purple = Color(0xFF7B31F2);
    const radius = BorderRadius.all(Radius.circular(15));
    const placeholder = ColoredBox(
      color: Color(0xFFF3EDF9),
      child: Center(
        child: Icon(
          Icons.campaign_outlined,
          color: Color(0xFFA475EE),
          size: 38,
        ),
      ),
    );
    return Material(
      color: Colors.white,
      shape: const RoundedRectangleBorder(
        side: BorderSide(color: Color(0xFFD2D2D2)),
        borderRadius: radius,
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: AspectRatio(
                  aspectRatio: 286 / 192,
                  child: image == null
                      ? placeholder
                      : Image.network(
                          image,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => placeholder,
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 18, bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Colors.black,
                      ),
                    ),
                  ),
                  if (applied != null)
                    Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFFCAA7FC), purple],
                        ),
                        borderRadius: BorderRadius.horizontal(
                          left: Radius.circular(20),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.group,
                            size: 14,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$applied Applied',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (media.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (var i = 0; i < media.length; i++) ...[
                      if (i > 0)
                        Container(
                          height: 18,
                          width: 1,
                          color: const Color(0xFFD2D2D2),
                        ),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(media[i].$3, size: 20, color: Colors.black),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                media[i].$2,
                                style: const TextStyle(fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 28, 13, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: outlined ? Colors.white : purple,
                        borderRadius: BorderRadius.circular(24),
                        border: outlined
                            ? Border.all(color: const Color(0xFFA475EE))
                            : null,
                      ),
                      child: Text(
                        status,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: outlined
                              ? const Color(0xFF8450DE)
                              : Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  if (!outlined && deadline.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    const Icon(Icons.access_time, size: 19),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        deadline,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
