import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../services/home_api.dart';
import '../../services/instagram_access_gate.dart';
import '../../services/notification_api.dart';
import '../shared/home_media.dart';
import '../brand/ai/ai_screen.dart';
import '../brand/account_recovery/account_recovery_screen.dart';
import 'creator_chat_screen.dart';
import 'collab_charges_screen.dart';
import 'media_kit_screen.dart';
import 'creator_profile_screen.dart';
import 'explore_screen.dart';
import 'creator_search_screen.dart';
import 'audio_screen.dart';
import 'growth_tips_reel_screen.dart';
import 'smart_auto_dm_screen.dart';
import 'refer_earn_screen.dart';
import 'wallet_screen.dart';
import '../shared/notifications_screen.dart';
import '../shared/articles_screen.dart';

class CreatorHomeScreen extends StatefulWidget {
  const CreatorHomeScreen({super.key});

  @override
  State<CreatorHomeScreen> createState() => _CreatorHomeScreenState();
}

class _CreatorHomeScreenState extends State<CreatorHomeScreen> {
  final _growthTipsKey = GlobalKey();
  int _selectedTabIndex = 0;
  List<Map<String, dynamic>> _banners = [];
  bool _bannersLoading = false;
  String? _bannersError;
  List<Map<String, dynamic>> _videos = [];
  bool _videosLoading = true;
  String? _videosError;
  List<Map<String, dynamic>> _trendingAudios = [];
  int _unreadNotifications = 0;

  @override
  void initState() {
    super.initState();
    _loadHome();
  }

  Future<void> _loadHome() async {
    if (mounted) {
      setState(() {
        _videosLoading = true;
        _videosError = null;
      });
    }
    String? videosError;
    final videosRequest = HomeApi.videos('creator').catchError((Object error) {
      videosError =
          'Growth Tips are temporarily unavailable. Tap retry to try again.';
      return <Map<String, dynamic>>[];
    });
    final bannerRequest = _loadBanners();
    final unreadRequest = _refreshUnreadCount();
    final results = await Future.wait([
      videosRequest,
      _loadListSafely(HomeApi.trendingAudios),
    ]);
    if (!mounted) return;
    setState(() {
      _videos = results[0];
      _videosError = videosError;
      _videosLoading = false;
      _trendingAudios = results[1];
    });
    await Future.wait([bannerRequest, unreadRequest]);
  }

  Future<List<Map<String, dynamic>>> _loadListSafely(
    Future<List<Map<String, dynamic>>> Function() loader,
  ) async {
    try {
      return await loader();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _loadBanners() async {
    if (_bannersLoading) return;
    setState(() {
      _bannersLoading = true;
      _bannersError = null;
    });
    try {
      final banners = await HomeApi.banners();
      if (mounted) setState(() => _banners = banners);
    } catch (_) {
      if (mounted) setState(() => _bannersError = 'Could not load banners.');
    } finally {
      if (mounted) setState(() => _bannersLoading = false);
    }
  }

  Future<void> _refreshUnreadCount() async {
    try {
      final count = await NotificationApi.unreadCount();
      if (mounted) setState(() => _unreadNotifications = count);
    } catch (_) {
      // Keep the last unread count when the request fails.
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        resizeToAvoidBottomInset: false,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SizedBox.expand(
              child: Stack(
                children: [
                  SafeArea(
                    child: RefreshIndicator(
                      onRefresh: _loadHome,
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 16),

                            _buildTopBar(),

                            const SizedBox(height: 16),

                            _buildSearchBar(),

                            const SizedBox(height: 16),

                            _buildBannerSlider(),

                            const SizedBox(height: 16),

                            _buildActionCategories(),

                            const SizedBox(height: 24),

                            _buildTrendingAudioSection(),

                            const SizedBox(height: 24),

                            _buildGrowthTips(),

                            const SizedBox(height: 36),

                            _buildFooterBlock(),

                            const SizedBox(height: 100),
                          ],
                        ),
                      ),
                    ),
                  ),

                  _buildBottomNavigationBar(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 120,
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xD99E8EFE),
              borderRadius: BorderRadius.circular(20),
            ),
            child: ClipRect(
              child: Center(
                child: MarqueeText(
                  text: 'SNAAPII',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),

          Row(
            children: [
              _buildTopIconCircle(
                Icons.play_circle_outline,
                onTap: _openGrowthTip(
                  _videos.indexWhere(
                    (video) => HomeApi.mediaUrl(video['video_url']) != null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _notificationButton(),
              const SizedBox(width: 8),
              _buildTopIconCircle(
                Icons.account_balance_wallet_outlined,
                onTap: () {
                  Get.to(() => const WalletScreen());
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTopIconCircle(IconData icon, {required VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFEBE8FC), width: 1.5),
        ),
        child: Icon(icon, color: Colors.black, size: 20),
      ),
    );
  }

  Widget _notificationButton() => Stack(
    clipBehavior: Clip.none,
    children: [
      _buildTopIconCircle(
        Icons.notifications_none_outlined,
        onTap: () async {
          await Get.to(() => const NotificationsScreen());
          if (mounted) await _refreshUnreadCount();
        },
      ),
      if (_unreadNotifications > 0)
        Positioned(
          right: -2,
          top: -2,
          child: Container(
            constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Colors.red,
              shape: BoxShape.circle,
            ),
            child: Text(
              _unreadNotifications > 9 ? '9+' : '$_unreadNotifications',
              style: const TextStyle(color: Colors.white, fontSize: 10),
            ),
          ),
        ),
    ],
  );

  Widget _buildSearchBar() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: CreatorSearchBar(
      onTap: () => Get.to(() => const CreatorSearchScreen()),
    ),
  );

  Widget _buildBannerSlider() => HomeBanners(
    banners: _banners,
    isLoading: _bannersLoading,
    errorMessage: _bannersError,
    onRetry: _loadBanners,
  );

  Widget _buildActionCategories() => HomeShortcuts(
    children: [
      HomeShortcut(
        'ai_icon.png',
        'AI',
        onTap: () => Get.to(() => const AiScreen(isCreator: true)),
      ),
      HomeShortcut(
        'smart_dm_icon.png',
        'Smart Auto DM',
        onTap: () async {
          if (await InstagramAccessGate.requireConnection('Smart Auto DM') &&
              mounted) {
            Get.to(() => const SmartAutoDmScreen());
          }
        },
      ),
      HomeShortcut(
        'invite_earn_icon.png',
        'Invite & Earn',
        onTap: () => Get.to(() => const ReferEarnScreen()),
      ),
      HomeShortcut(
        'article_icon.png',
        'Articles',
        onTap: () => Get.to(() => const ArticlesScreen(audience: 'creator')),
      ),
      HomeShortcut(
        'collab_charges_icon.png',
        'Collab Charges',
        onTap: () => Get.to(() => const CollabChargesScreen()),
      ),
      HomeShortcut(
        'account_recovery_icon.png',
        'Account Recovery',
        onTap: () => Get.to(() => const AccountRecoveryScreen()),
      ),
      const HomeShortcut('invoice_generate_icon.png', 'Invoice Generator'),
      const HomeShortcut('creator_cam_icon.png', 'Creator Cam'),
      const HomeShortcut('instagram_health_icon.png', 'Instagram Health'),
      HomeShortcut(
        'brand_insight_icon.png',
        'Growth Tips',
        onTap: () {
          final section = _growthTipsKey.currentContext;
          if (section != null) {
            Scrollable.ensureVisible(
              section,
              duration: const Duration(milliseconds: 280),
            );
          }
        },
      ),
      HomeShortcut(
        'brand_insight_icon.png',
        'IG Trending Audio',
        onTap: () => Get.to(() => const AudioScreen()),
      ),
      HomeShortcut(
        'create_compaign_icon.png',
        'Explore Campaigns',
        onTap: () => Get.to(() => const ExploreScreen()),
      ),
      HomeShortcut(
        'media_kit_icon.png',
        'Media Kit',
        onTap: () => Get.to(() => const MediaKitScreen()),
      ),
    ],
  );

  Widget _buildTrendingAudioSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Instagram Trending Audio',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              TextButton.icon(
                onPressed: () => Get.to(() => const AudioScreen()),
                icon: const Text(
                  'View all',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: Color(0xFF6B4EFF),
                  ),
                ),
                label: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 13,
                  color: Color(0xFF6B4EFF),
                ),
                iconAlignment: IconAlignment.end,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_trendingAudios.isEmpty)
            Container(
              height: 100,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFF8F6FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE6DFFF)),
              ),
              child: const Text(
                'No trending audio available yet.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: Color(0xFF6B7280),
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F6FF),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE6DFFF)),
              ),
              child: Column(
                children: List.generate(
                  _trendingAudios.length > 3 ? 3 : _trendingAudios.length,
                  (index) => Column(
                    children: [
                      _buildTrendingAudioListItem(_trendingAudios[index]),
                      if (index < _trendingAudios.length - 1 && index < 2)
                        const Divider(height: 20, color: Color(0xFFE6DFFF)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTrendingAudioListItem(Map<String, dynamic> audio) {
    final song = audio['song_name']?.toString().trim();
    final singer = audio['singer_name']?.toString().trim();
    return GestureDetector(
      onTap: () => Get.to(() => const AudioScreen()),
      child: Row(
        children: [
          TrendingAudioThumbnail(cover: audio['cover_image_url']),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song == null || song.isEmpty ? 'Trending audio' : song,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF1E1A34),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  singer == null || singer.isEmpty ? 'Instagram audio' : singer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 15,
            color: Color(0xFF6B4EFF),
          ),
        ],
      ),
    );
  }

  VoidCallback? _openGrowthTip(int index) {
    if (index < 0 || HomeApi.mediaUrl(_videos[index]['video_url']) == null) {
      return null;
    }
    return () => Get.to(
      () => GrowthTipsReelScreen(videos: _videos, initialIndex: index),
    );
  }

  Widget _buildGrowthTips() => HomeVideos(
    key: _growthTipsKey,
    heading: 'Growth Tips',
    description: 'Simple creator marketing tips to boost reach and sales',
    videos: _videos,
    isLoading: _videosLoading,
    errorMessage: _videosError,
    emptyMessage: 'No Growth Tips videos available yet.',
    onRetry: _loadHome,
    onOpenVideo: _openGrowthTip,
  );

  Widget _buildFooterBlock() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: const Text(
              'Everything a Creator\nNeeds. 🚀',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 34,
                fontWeight: FontWeight.bold,
                color: Color(0xFFC5C5C5),
                height: 1.3,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Text(
                'Protected with Official ',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  color: Color(0xFF666666),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 13),
              Image.asset(
                'assets/images/meta.png',
                width: 30,
                height: 30,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 13),
              const Text(
                'Meta APIs',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 16,
                  color: Color(0xFF666666),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const Text(
            'Security',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              color: Color(0xFF666666),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
    return Positioned(
      left: 16,
      right: 16,
      bottom: 24,
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          color: const Color(0xFF9E8EFE),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF9E8EFE).withValues(alpha: 0.4),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            GestureDetector(
              onTap: () => setState(() => _selectedTabIndex = 0),
              child: _buildNavIcon(
                'assets/images/home_icon.png',
                isActive: _selectedTabIndex == 0,
                width: 20,
                height: 20,
              ),
            ),
            GestureDetector(
              onTap: () => Get.to(() => const ExploreScreen()),
              child: _buildNavIcon(
                'assets/images/explore_icon.png',
                isActive: _selectedTabIndex == 1,
                width: 22,
                height: 20,
              ),
            ),
            GestureDetector(
              onTap: () => Get.to(() => const AiScreen(isCreator: true)),
              child: _buildNavIcon(
                'assets/images/ai_icon.png',
                isActive: _selectedTabIndex == 2,
                width: 24,
                height: 20,
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Get.to(() => const CreatorChatScreen()),
              child: _buildNavIcon(
                'assets/images/message_icon.png',
                isActive: _selectedTabIndex == 3,
                width: 21,
                height: 20,
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Get.to(() => const CreatorProfileScreen()),
              child: _buildNavIcon(
                'assets/images/person_icon.png',
                isActive: _selectedTabIndex == 4,
                width: 20,
                height: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavIcon(
    dynamic icon, {
    bool isActive = false,
    double width = 24,
    double height = 24,
  }) {
    return Container(
      color: Colors.transparent,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedScale(
            scale: isActive ? 1.25 : 1.0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutBack,
            child: icon is IconData
                ? Icon(icon, color: Colors.white, size: height)
                : Image.asset(
                    icon,
                    width: width,
                    height: height,
                    color: Colors.white,
                    fit: BoxFit.contain,
                  ),
          ),
          if (isActive) ...[
            const SizedBox(height: 8),
            Container(
              width: 30,
              height: 2.5,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class MarqueeText extends StatefulWidget {
  final String text;
  final TextStyle style;

  const MarqueeText({super.key, required this.text, required this.style});

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _offsetAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 2500),
      vsync: this,
    );

    _offsetAnimation = TweenSequence<Offset>([
      TweenSequenceItem(
        tween: Tween<Offset>(
          begin: const Offset(1.5, 0.0),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.fastOutSlowIn)),
        weight: 20,
      ),
      TweenSequenceItem(tween: ConstantTween<Offset>(Offset.zero), weight: 50),
      TweenSequenceItem(
        tween: Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(-1.5, 0.0),
        ).chain(CurveTween(curve: Curves.fastOutSlowIn)),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: ConstantTween<Offset>(const Offset(1.5, 0.0)),
        weight: 10,
      ),
    ]).animate(_controller);

    _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _offsetAnimation,
      child: Text(
        widget.text,
        style: widget.style,
        maxLines: 1,
        overflow: TextOverflow.visible,
      ),
    );
  }
}
