import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../shared/role_navigation.dart';
import '../../../widgets/custom_button.dart';
import 'home_screen.dart';
import 'basic_details_screen.dart';
import '../ai/ai_screen.dart';
import '../chat/chat_screen.dart';
import 'campaign_details_screen.dart';
import '../../../services/campaign_api.dart';
import '../../../services/auth_api.dart';
import '../../../services/home_api.dart';
import '../../../models/campaign_draft.dart';
import '../../../services/collaboration_api.dart';
import '../../shared/campaign_sample_video.dart';

class MyCampaign2Screen extends StatefulWidget {
  final String initialTab;

  const MyCampaign2Screen({super.key, this.initialTab = 'Published'});

  @override
  State<MyCampaign2Screen> createState() => _MyCampaign2ScreenState();
}

class _MyCampaign2ScreenState extends State<MyCampaign2Screen> {
  int _selectedTabIndex = 1;
  late String _activeCampaignTab;
  List<Map<String, dynamic>> _campaigns = const [];
  Map<String, int> _applicationCounts = const {};
  bool _applicationCountsAvailable = false;
  bool _isLoading = true;
  int _campaignLoadVersion = 0;

  @override
  void initState() {
    super.initState();
    _activeCampaignTab = widget.initialTab;
    _loadCampaigns();
  }

  String? _statusForTab(String tab) {
    switch (tab.toLowerCase()) {
      case 'draft':
        return 'draft';
      case 'pending':
        return 'pending';
      case 'reject':
      case 'rejected':
        return 'rejected';
      default:
        return null;
    }
  }

  Future<void> _loadCampaigns({String? tab}) async {
    final requestedTab = tab ?? _activeCampaignTab;
    final loadVersion = ++_campaignLoadVersion;
    if (mounted) setState(() => _isLoading = true);
    try {
      final campaigns = await CampaignApi.mine(
        status: _statusForTab(requestedTab),
      );
      List<Map<String, dynamic>> applications = const [];
      var countsAvailable = false;
      try {
        applications = await CollaborationApi.applications();
        countsAvailable = true;
      } on ApiException {
        // Keep campaign cards visible while making unavailable counts explicit.
      }
      final counts = <String, int>{};
      for (final application in applications) {
        final status = CollaborationApi.applicationStatus(application);
        if (status == 'rejected') continue;
        final campaignId = application['campaign_id']?.toString();
        if (campaignId != null && campaignId.isNotEmpty) {
          counts.update(campaignId, (count) => count + 1, ifAbsent: () => 1);
        }
      }
      if (mounted && loadVersion == _campaignLoadVersion) {
        setState(() {
          _campaigns = campaigns;
          _applicationCounts = counts;
          _applicationCountsAvailable = countsAvailable;
        });
      }
    } on ApiException {
      // Preserve an empty state when a deployed backend has no campaigns yet.
    } finally {
      if (mounted && loadVersion == _campaignLoadVersion) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<Map<String, dynamic>> get _visibleCampaigns {
    final status = _activeCampaignTab.toLowerCase();
    return _campaigns.where((campaign) {
      final value = campaign['status']?.toString().toLowerCase() ?? '';
      if (status == 'published') {
        return value == 'published' || value == 'approved' || value == 'active';
      }
      if (status == 'pending') {
        return value == 'pending';
      }
      if (status == 'reject' || status == 'rejected') {
        return value == 'reject' || value == 'rejected';
      }
      return value == 'draft';
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF5600CA),
        resizeToAvoidBottomInset: false,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SizedBox.expand(
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 37),

                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16.0,
                          vertical: 8.0,
                        ),
                        child: Row(
                          children: [
                            const Text(
                              'My Campaign',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 24,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      Expanded(
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(30),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 24),

                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16.0,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(30),
                                    border: Border.all(
                                      color: const Color(0xFFEBE8FC),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      _buildSegmentTab('Published'),
                                      _buildSegmentTab('Pending'),
                                      _buildSegmentTab('Rejected'),
                                      _buildSegmentTab('Draft'),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),
                              if (_isLoading)
                                const Expanded(
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                )
                              else if (_visibleCampaigns.isNotEmpty)
                                Expanded(
                                  child: ListView.separated(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16.0,
                                      vertical: 4,
                                    ),
                                    itemCount: _visibleCampaigns.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 14),
                                    itemBuilder: (context, index) =>
                                        _buildPendingCampaignCard(
                                          _visibleCampaigns[index],
                                        ),
                                  ),
                                )
                              else ...[
                                const SizedBox(height: 176),

                                const Text(
                                  'No Campaign Available',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFF8E8E93),
                                  ),
                                ),
                                const SizedBox(height: 220),

                                Center(
                                  child: CustomButton(
                                    text: 'Create Campaign',
                                    width: 263.0,
                                    isGradient: true,
                                    onTap: () => Get.to(
                                      () => const BasicDetailsScreen(),
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 50),
                            ],
                          ),
                        ),
                      ),
                    ],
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

  Widget _buildSegmentTab(String title) {
    final bool isSelected = _activeCampaignTab == title;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _activeCampaignTab = title;
          });
          _loadCampaigns(tab: title);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF6B4EFF) : Colors.transparent,
            borderRadius: BorderRadius.circular(25),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected ? Colors.white : const Color(0xFFB18CFF),
            ),
          ),
        ),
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
              onTap: () => Get.offAll(() => const HomeScreen()),
              child: _buildNavIcon(
                'assets/images/home_icon.png',
                isActive: _selectedTabIndex == 0,
                width: 20,
                height: 20,
              ),
            ),
            GestureDetector(
              onTap: () => setState(() => _selectedTabIndex = 1),
              child: _buildNavIcon(
                'assets/images/create_compaign_icon.png',
                isActive: _selectedTabIndex == 1,
                width: 26,
                height: 20,
              ),
            ),
            GestureDetector(
              onTap: () => Get.to(() => const AiScreen()),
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

  Widget _buildPendingCampaignCard(Map<String, dynamic> campaign) {
    final imageUrl = HomeApi.campaignImageUrl(campaign['campaign_image']);
    const placeholder = SizedBox(
      height: 160,
      child: ColoredBox(
        color: Color(0xFFEDE8FF),
        child: Icon(Icons.image_outlined, color: Color(0xFF9E8EFE)),
      ),
    );
    final isDraft = _activeCampaignTab.toLowerCase() == 'draft';
    final campaignId = (campaign['id'] ?? campaign['campaign_id'])?.toString();
    final applications = campaignId == null
        ? null
        : _applicationCounts[campaignId] ?? 0;
    final creatorGoal =
        int.tryParse(campaign['number_of_influencers']?.toString() ?? '') ?? 0;
    final progress = applications == null || creatorGoal <= 0
        ? 0.0
        : (applications / creatorGoal).clamp(0.0, 1.0).toDouble();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        if (!await AuthApi.validateStoredSession() || !mounted) return;
        if (isDraft) {
          CampaignDraft.current.loadFromCampaign(campaign);
          Get.to(() => const BasicDetailsScreen());
        } else {
          await Get.to(() => CampaignDetailsScreen(campaign: campaign));
          if (mounted) await _loadCampaigns();
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF9F8FF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFD6C8FF), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: imageUrl == null
                    ? placeholder
                    : Image.network(
                        imageUrl,
                        height: 160,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => placeholder,
                      ),
              ),
            ),
            CampaignSampleVideo(url: campaign['sample_video']),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        campaign['campaign_name']?.toString() ?? 'Campaign',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.black,
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEBE8FC),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Image.asset(
                              'assets/images/money_icon.png',
                              width: 20,
                              height: 20,
                              color: const Color(0xFF9E8EFE),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '₹ ${campaign['budget_per_influencer'] ?? 0}',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.black,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Text(
                    'Influencer Required: ${campaign['number_of_influencers'] ?? 0}',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFB18CFF),
                    ),
                  ),
                  const SizedBox(height: 8),

                  Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEBE8FC),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: progress,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF9E8EFE),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  Text(
                    !_applicationCountsAvailable || applications == null
                        ? 'Application count unavailable'
                        : '$applications of $creatorGoal influencers found',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF888888),
                    ),
                  ),
                  const SizedBox(height: 16),

                  _buildCardPills(campaign),

                  const SizedBox(height: 16),

                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: Color(0xFFEBE8FC),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_forward,
                        color: Colors.black,
                        size: 25,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardPills(Map<String, dynamic> campaign) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFEBE8FC),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: IntrinsicHeight(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildPillItem(
              Icons.smart_display_outlined,
              'Reel ${campaign['reels'] ?? 0}',
            ),
            const VerticalDivider(
              color: Color(0xFFB8A8FF),
              thickness: 1,
              width: 1,
            ),
            _buildPillItem(
              Icons.play_circle_outline,
              'Story ${campaign['stories'] ?? 0}',
            ),
            const VerticalDivider(
              color: Color(0xFFB8A8FF),
              thickness: 1,
              width: 1,
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/images/instagram_icon.png',
                    width: 24,
                    height: 24,
                    color: const Color(0xFF6B4EFF),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Post ${campaign['posts'] ?? 0}',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2D007C),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPillItem(IconData icon, String label) {
    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 28, color: const Color(0xFF6B4EFF)),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D007C),
            ),
          ),
        ],
      ),
    );
  }
}
