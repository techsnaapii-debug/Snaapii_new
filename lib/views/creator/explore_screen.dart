import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:snaapii/widgets/creator_widget/creator_bottom_nav_bar.dart';
import 'package:snaapii/widgets/creator_widget/explore_action_pill.dart';
import 'package:snaapii/widgets/creator_widget/explore_card_item.dart';

import '../../services/auth_api.dart';
import '../../services/home_api.dart';
import '../../services/saved_campaigns.dart';
import 'campaign_details_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  int _currentCardIndex = 0;
  int _activeActionButtonIndex = 1;
  bool _isLiked = false;
  bool _isBookmarked = false;
  bool _isLoading = true;
  bool _savingBookmark = false;
  String? _error;
  List<Map<String, dynamic>> _campaigns = const [];
  final PageController _cardPageController = PageController(
    viewportFraction: 0.85,
    initialPage: 0,
  );

  @override
  void initState() {
    super.initState();
    _loadCampaigns();
  }

  Future<void> _loadCampaigns() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final campaigns = await HomeApi.creatorCampaigns();
      if (mounted) {
        setState(() => _campaigns = campaigns);
        await _refreshBookmark(_currentCardIndex);
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshBookmark(int index) async {
    if (index < 0 || index >= _campaigns.length) return;
    final id = _campaignId(_campaigns[index]);
    if (id == null) return;
    try {
      final saved = await SavedCampaigns.contains(id);
      if (mounted && index == _currentCardIndex) {
        setState(() => _isBookmarked = saved);
      }
    } on ApiException {
      if (mounted) setState(() => _isBookmarked = false);
    }
  }

  Object? _campaignId(Map<String, dynamic> campaign) =>
      campaign['id'] ?? campaign['campaign_id'];

  Future<void> _toggleBookmark() async {
    if (_savingBookmark || _campaigns.isEmpty) return;
    final id = _campaignId(_campaigns[_currentCardIndex]);
    if (id == null) return;
    setState(() => _savingBookmark = true);
    try {
      final saved = await SavedCampaigns.toggle(id);
      if (mounted) {
        setState(() {
          _isBookmarked = saved;
          _activeActionButtonIndex = 0;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _savingBookmark = false);
    }
  }

  Future<void> _openCampaign(Map<String, dynamic> campaign) async {
    if (!await AuthApi.validateStoredSession() || !mounted) return;
    await Get.to(() => CampaignDetailsScreen(campaign: campaign));
    await _refreshBookmark(_currentCardIndex);
  }

  @override
  void dispose() {
    _cardPageController.dispose();
    super.dispose();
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
                    child: Column(
                      children: [
                        const SizedBox(height: 8),

                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20.0,
                            vertical: 6.0,
                          ),
                          child: Row(
                            children: [
                              const Text(
                                'Explore',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 24,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF6B4EFF),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 8),

                        const Center(
                          child: Text(
                            'Find inspiring content tailored for you',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF1E1A34),
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        Expanded(
                          child: Center(
                            child: SingleChildScrollView(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _isLoading
                                      ? const SizedBox(
                                          height: 390,
                                          child: Center(
                                            child: CircularProgressIndicator(),
                                          ),
                                        )
                                      : _error != null
                                      ? SizedBox(
                                          height: 390,
                                          child: Center(
                                            child: Padding(
                                              padding: const EdgeInsets.all(24),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    _error!,
                                                    textAlign: TextAlign.center,
                                                  ),
                                                  const SizedBox(height: 12),
                                                  OutlinedButton(
                                                    onPressed: _loadCampaigns,
                                                    child: const Text('Retry'),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        )
                                      : _campaigns.isEmpty
                                      ? const SizedBox(
                                          height: 390,
                                          child: Center(
                                            child: Text(
                                              'No published campaigns available yet.',
                                            ),
                                          ),
                                        )
                                      : _buildCardDeck(),

                                  const SizedBox(height: 24),

                                  ExploreActionPill(
                                    activeIndex: _activeActionButtonIndex,
                                    isBookmarked: _isBookmarked,
                                    isLiked: _isLiked,
                                    onBookmarkTap: _toggleBookmark,
                                    onLikeTap: () {
                                      setState(() {
                                        _activeActionButtonIndex = 1;
                                        _isLiked = !_isLiked;
                                      });
                                    },
                                    onShareTap: () {
                                      setState(() {
                                        _activeActionButtonIndex = 2;
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 90),
                      ],
                    ),
                  ),

                  const CreatorBottomNavBar(selectedTabIndex: 1),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardDeck() {
    return SizedBox(
      height: 390,
      child: PageView.builder(
        controller: _cardPageController,
        itemCount: _campaigns.length,
        physics: const BouncingScrollPhysics(),
        onPageChanged: (index) {
          setState(() {
            _currentCardIndex = index;
          });
          _refreshBookmark(index);
        },
        itemBuilder: (context, index) {
          final cardData = _campaigns[index];
          return AnimatedBuilder(
            animation: _cardPageController,
            builder: (context, child) {
              double value = 1.0;
              if (_cardPageController.position.haveDimensions) {
                value = _cardPageController.page! - index;
                value = (1 - (value.abs() * 0.15)).clamp(0.85, 1.0);
              } else {
                value = index == _currentCardIndex ? 1.0 : 0.85;
              }
              return Center(
                child: SizedBox(height: value * 380, width: 325, child: child),
              );
            },
            child: ExploreCardItem(
              cardData: cardData,
              onTap: () => _openCampaign(cardData),
            ),
          );
        },
      ),
    );
  }
}
