import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../shared/role_navigation.dart';
import '../../../services/home_api.dart';
import '../../../services/instagram_access_gate.dart';
import '../../../services/notification_api.dart';
import '../../shared/home_media.dart';
import 'my_campaign_screen.dart';
import 'basic_details_screen.dart';
import 'video_player_screen.dart';
import '../ai/ai_screen.dart';
import '../chat/chat_screen.dart';
import '../profile/wallet_screen.dart';
import '../../creator/smart_auto_dm_screen.dart';
import '../account_recovery/account_recovery_screen.dart';
import '../../shared/notifications_screen.dart';
import '../../shared/articles_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _brandInsightsKey = GlobalKey();
  int _selectedTabIndex = 0;
  List<Map<String, dynamic>> _banners = [];
  bool _bannersLoading = false;
  String? _bannersError;
  List<Map<String, dynamic>> _videos = [];
  String? _homeError;
  String _search = '';
  int _unreadNotifications = 0;

  @override
  void initState() {
    super.initState();
    _loadHome();
  }

  Future<void> _loadHome() async {
    final bannerRequest = _loadBanners();
    final unreadRequest = _refreshUnreadCount();
    try {
      final videos = await HomeApi.videos('brand');
      if (!mounted) return;
      setState(() {
        _videos = videos;
        _homeError = null;
      });
    } catch (error) {
      if (mounted) setState(() => _homeError = error.toString());
    } finally {
      await Future.wait([bannerRequest, unreadRequest]);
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
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 16),

                            _buildTopBar(),

                            const SizedBox(height: 16),

                            _buildSearchBar(),

                            if (_homeError != null)
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  _homeError!,
                                  style: const TextStyle(color: Colors.red),
                                ),
                              ),

                            const SizedBox(height: 16),

                            _buildBannerSlider(),

                            const SizedBox(height: 12),

                            _buildActionCategories(),

                            const SizedBox(height: 10),

                            _buildBrandInsights(),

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
                onTap: () {
                  if (_videos.isEmpty) return;
                  final video = _videos.first;
                  final url = HomeApi.mediaUrl(video['video_url']);
                  if (url == null) return;
                  Get.to(
                    () => VideoPlayerScreen(
                      title: video['title']?.toString() ?? 'Video',
                      duration: '0:00',
                      previewWidget: const SizedBox(),
                      videoUrl: url,
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),
              _notificationButton(),
              const SizedBox(width: 8),
              _buildTopIconCircle(
                Icons.account_balance_wallet_outlined,
                onTap: () => Get.to(() => const WalletScreen()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTopIconCircle(IconData icon, {VoidCallback? onTap}) {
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

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD6C8FF), width: 1.5),
        ),
        child: Row(
          children: [
            const SizedBox(width: 12),
            const Icon(Icons.search, color: Color(0xFFCCCCCC), size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                onChanged: (value) =>
                    setState(() => _search = value.trim().toLowerCase()),
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 15,
                  color: Colors.black,
                ),
                decoration: InputDecoration(
                  hintText: 'Search',
                  hintStyle: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 15,
                    color: Color(0xFFCCCCCC),
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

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
        onTap: () => Get.to(() => const AiScreen()),
      ),
      HomeShortcut(
        'create_compaign_icon.png',
        'Create Campaign',
        onTap: () => Get.to(() => const BasicDetailsScreen()),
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
        'article_icon.png',
        'Articles',
        onTap: () => Get.to(() => const ArticlesScreen(audience: 'brand')),
      ),
      HomeShortcut(
        'account_recovery_icon.png',
        'Account Recovery',
        onTap: () => Get.to(() => const AccountRecoveryScreen()),
      ),
      const HomeShortcut('invoice_generate_icon.png', 'Invoice Generator'),
      const HomeShortcut('creator_cam_icon.png', 'Creator Cam'),
      HomeShortcut(
        'brand_insight_icon.png',
        'Brand Insight',
        onTap: () {
          final section = _brandInsightsKey.currentContext;
          if (section != null) {
            Scrollable.ensureVisible(
              section,
              duration: const Duration(milliseconds: 280),
            );
          }
        },
      ),
    ],
  );

  Widget _buildBrandInsights() => HomeVideos(
    key: _brandInsightsKey,
    heading: 'Brand Insights',
    videos: _videos
        .where(
          (video) =>
              video['title']?.toString().toLowerCase().contains(_search) ??
              false,
        )
        .toList(),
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
            child: Text(
              'Discover.\nCollaborate. Grow. 🚀',
              style: const TextStyle(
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
              onTap: () => Get.to(() => const MyCampaignScreen()),
              child: _buildNavIcon(
                'assets/images/create_compaign_icon.png',
                isActive: _selectedTabIndex == 1,
                width: 26,
                height: 20,
              ),
            ),
            GestureDetector(
              onTap: () {
                Get.to(() => const AiScreen());
              },
              child: _buildNavIcon(
                'assets/images/ai_icon.png',
                isActive: _selectedTabIndex == 2,
                width: 24,
                height: 20,
              ),
            ),

            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Get.to(() => const ChatScreen()),
              child: _buildNavIcon(
                'assets/images/message_icon.png',
                isActive: _selectedTabIndex == 3,
                width: 21,
                height: 20,
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: RoleNavigation.openCurrentProfile,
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
