import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:snaapii/widgets/app_back_icon.dart';

import '../../../services/auth_api.dart';
import '../../../services/campaign_api.dart';
import '../../../services/collaboration_api.dart';
import '../../../services/home_api.dart';
import '../../../services/profile_api.dart';
import '../../shared/deals_screen.dart';

class CampaignDetailsScreen extends StatefulWidget {
  const CampaignDetailsScreen({super.key, required this.campaign});

  final Map<String, dynamic> campaign;

  @override
  State<CampaignDetailsScreen> createState() => _CampaignDetailsScreenState();
}

class _CampaignDetailsScreenState extends State<CampaignDetailsScreen> {
  String _activeTab = 'Applied';
  late Map<String, dynamic> _campaign;
  List<Map<String, dynamic>> _applications = const [];
  Map<String, Map<String, dynamic>> _creatorProfiles = const {};
  bool _loading = false;
  bool _acting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _campaign = Map<String, dynamic>.from(widget.campaign);
    _load();
  }

  Future<void> _load() async {
    if (_acting || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final campaignId = _campaignId;
      if (campaignId == null || campaignId <= 0) {
        throw const ApiException('This campaign is missing its backend ID.');
      }
      final applications = await CollaborationApi.applications(
        campaignId: campaignId,
      );
      try {
        final refreshed = await CampaignApi.getById(campaignId);
        if (mounted) _campaign = {..._campaign, ...refreshed};
      } on ApiException {
        // The original campaign card has the details needed for this screen.
      }
      final creatorIds = applications
          .map((application) => _creatorId(application))
          .whereType<String>()
          .where((id) => id.isNotEmpty)
          .toSet();
      final profiles = <String, Map<String, dynamic>>{};
      await Future.wait(
        creatorIds.map((creatorId) async {
          try {
            profiles[creatorId] = await ProfileApi.creatorById(creatorId);
          } on ApiException {
            // Keep application rows visible if a creator profile is unavailable.
          }
        }),
      );
      if (mounted) {
        setState(() {
          _applications = applications;
          _creatorProfiles = profiles;
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int? get _campaignId => int.tryParse(
    (widget.campaign['id'] ?? widget.campaign['campaign_id']).toString(),
  );

  String? _creatorId(Map<String, dynamic> application) =>
      (application['creator_id'] ?? application['creator_user_id'])?.toString();

  String _status(Map<String, dynamic> application) =>
      CollaborationApi.applicationStatus(application);

  bool _isSelected(Map<String, dynamic> application) =>
      const {'approved', 'completed'}.contains(_status(application));

  int get _pendingCount => _applications
      .where((application) => _status(application) == 'pending')
      .length;

  int get _selectedCount => _applications.where(_isSelected).length;

  int get _completedCount => _applications
      .where((application) => _status(application) == 'completed')
      .length;

  int get _goal =>
      int.tryParse(_campaign['number_of_influencers']?.toString() ?? '') ?? 0;

  List<Map<String, dynamic>> get _visibleApplications =>
      _applications.where((application) {
        return switch (_activeTab) {
          'Selected' => _isSelected(application),
          'Reject' => _status(application) == 'rejected',
          _ => _status(application) == 'pending',
        };
      }).toList();

  Future<void> _respond(int applicationId, {required bool approve}) async {
    if (_acting || _loading) return;
    setState(() => _acting = true);
    try {
      final result = await _confirmResponse(applicationId, approve: approve);
      if (!mounted) return;
      setState(() {
        _applications = [
          for (final application in _applications)
            if (application['application_id']?.toString() == '$applicationId')
              {...application, ...result}
            else
              application,
        ];
        _activeTab = approve ? 'Selected' : 'Reject';
      });
      _notice(approve ? 'Application approved.' : 'Application rejected.');
    } on ApiException catch (error) {
      _notice(error.message);
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  Future<Map<String, dynamic>> _confirmResponse(
    int applicationId, {
    required bool approve,
  }) async {
    try {
      return await CollaborationApi.respondToApplication(
        applicationId: applicationId,
        approve: approve,
      );
    } on ApiException catch (error) {
      // A timed-out response can still leave the application processed.
      final campaignId = _campaignId;
      if (campaignId == null) rethrow;
      List<Map<String, dynamic>> applications;
      try {
        applications = await CollaborationApi.applications(
          campaignId: campaignId,
        );
      } on ApiException {
        throw error;
      }
      if (mounted) setState(() => _applications = applications);
      final updated = applications.firstWhereOrNull(
        (application) =>
            int.tryParse('${application['application_id']}') == applicationId,
      );
      if (updated != null &&
          (approve
              ? _isSelected(updated) &&
                    (int.tryParse('${updated['deal_id']}') ?? 0) > 0
              : _status(updated) == 'rejected')) {
        return updated;
      }
      rethrow;
    }
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final title = _campaign['campaign_name']?.toString().trim();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTopBar(),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                child: Text(
                  title == null || title.isEmpty
                      ? 'Manage creator applications for this campaign.'
                      : 'Manage creator applications for $title.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                    color: Colors.black87,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildDashboardSection(),
              const SizedBox(height: 16),
              _buildTabs(),
              const SizedBox(height: 12),
              Expanded(child: _buildCreatorList()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Get.back(),
            child: const AppBackIcon(),
          ),
          const SizedBox(width: 8),
          const Text(
            'Campaign Details',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: Color(0xFF6B4EFF),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 7,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE0E0E0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _dashboardIcon(Icons.assignment),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Application\nStatus',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildStatusRow('Approve:', '$_selectedCount'),
                    const SizedBox(height: 8),
                    _buildStatusRow('Pending:', '$_pendingCount'),
                    const SizedBox(height: 8),
                    _buildStatusRow('Complete:', '$_completedCount'),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 9,
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE0E0E0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _dashboardIcon(Icons.people),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Participation Goal',
                                      style: TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '$_pendingCount applications in review',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 10,
                                        color: Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(left: 40),
                                child: Text(
                                  '$_applicationsCount/$_goal',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 28,
                                height: 28,
                                child: CircularProgressIndicator(
                                  value: _goal == 0
                                      ? 0
                                      : (_applicationsCount / _goal).clamp(
                                          0.0,
                                          1.0,
                                        ),
                                  backgroundColor: const Color(0xFFEBE8FC),
                                  color: const Color(0xFF9E8EFE),
                                  strokeWidth: 4,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE0E0E0)),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Total Progress',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            '$_applicationsCount',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Flexible(
                            child: Text(
                              'Total Applications',
                              maxLines: 2,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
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

  int get _applicationsCount => _applications.length;

  Widget _dashboardIcon(IconData icon) => Container(
    padding: const EdgeInsets.all(7),
    decoration: const BoxDecoration(
      color: Color(0xFFEBE8FC),
      shape: BoxShape.circle,
    ),
    child: Icon(icon, color: const Color(0xFF9E8EFE), size: 20),
  );

  Widget _buildStatusRow(String label, String value) => Row(
    children: [
      SizedBox(
        width: 76,
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 13,
            color: Colors.black87,
          ),
        ),
      ),
      Text(
        value,
        style: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );

  Widget _buildTabs() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFD6C8FF), width: 1.5),
      ),
      child: Row(
        children: [
          _buildTabItem('Applied'),
          _buildTabItem('Selected'),
          _buildTabItem('Reject'),
        ],
      ),
    ),
  );

  Widget _buildTabItem(String title) {
    final selected = _activeTab == title;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _activeTab = title),
        child: Container(
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF6B4EFF) : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCreatorList() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _load, child: const Text('Try again')),
          ],
        ),
      );
    }
    if (_visibleApplications.isEmpty) {
      return Center(
        child: Text(
          _activeTab == 'Applied'
              ? 'No creator applications yet.'
              : 'No ${_activeTab.toLowerCase()} creators yet.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            color: Color(0xFF888888),
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        itemCount: _visibleApplications.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) =>
            _buildCreatorCard(_visibleApplications[index]),
      ),
    );
  }

  Widget _buildCreatorCard(Map<String, dynamic> application) {
    final creator = _creatorProfiles[_creatorId(application)] ?? const {};
    final name = (application['creator_name'] ?? creator['name'])
        ?.toString()
        .trim();
    final displayName = name == null || name.isEmpty ? 'Creator' : name;
    final category =
        (application['category'] ??
                creator['category_name'] ??
                creator['category'])
            ?.toString()
            .trim();
    final categoryLabel = category == null || category.isEmpty ? '—' : category;
    final followers = _compactNumber(
      application['followers'] ?? creator['followers_count'],
    );
    final engagement = _formatMetric(
      application['engagement_rate'] ??
          creator['engagement_rate'] ??
          creator['engagement'],
    );
    final profileImage = HomeApi.mediaUrl(
      application['profile_picture_url'] ?? creator['profile_picture_url'],
    );
    final status = _status(application);
    final applicationId = int.tryParse(
      application['application_id']?.toString() ?? '',
    );
    final dealId = int.tryParse(application['deal_id']?.toString() ?? '');
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F8FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6C8FF)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                // The Figma creator row gives the profile photo more visual
                // weight than the smaller avatar used in the current build.
                radius: 38,
                backgroundColor: const Color(0xFFEBE8FC),
                foregroundImage: profileImage == null
                    ? null
                    : NetworkImage(profileImage),
                onForegroundImageError: profileImage == null ? null : (_, _) {},
                child: Text(
                  displayName.characters.first.toUpperCase(),
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF6B4EFF),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.person,
                          size: 14,
                          color: Color(0xFF9E8EFE),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '$followers Followers',
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 10,
                            color: Color(0xFF4A4A4A),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 1.5,
                          height: 16,
                          color: const Color(0xFF9E8EFE),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '$engagement Engagement',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 10,
                              color: Color(0xFF4A4A4A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (category != null && category.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCCBF4),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    categoryLabel,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10,
                      color: Color(0xFF282044),
                    ),
                  ),
                ),
            ],
          ),
          if (status == 'pending') ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 106,
                  height: 34,
                  child: ElevatedButton(
                    onPressed: _acting || (applicationId ?? 0) <= 0
                        ? null
                        : () => _respond(applicationId!, approve: false),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF23F46),
                      disabledBackgroundColor: const Color(0xFFF23F46),
                      foregroundColor: Colors.white,
                      disabledForegroundColor: Colors.white,
                      elevation: 0,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    child: const Text(
                      'Reject',
                      style: TextStyle(fontFamily: 'Poppins', fontSize: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 65),
                SizedBox(
                  width: 106,
                  height: 34,
                  child: ElevatedButton(
                    onPressed: _acting || (applicationId ?? 0) <= 0
                        ? null
                        : () => _respond(applicationId!, approve: true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF19965D),
                      disabledBackgroundColor: const Color(0xFF19965D),
                      foregroundColor: Colors.white,
                      disabledForegroundColor: Colors.white,
                      elevation: 0,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    child: const Text(
                      'Approve',
                      style: TextStyle(fontFamily: 'Poppins', fontSize: 14),
                    ),
                  ),
                ),
              ],
            ),
          ] else if (_isSelected(application) &&
              dealId != null &&
              dealId > 0) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => Get.to(
                () => DealConversationScreen(
                  key: ValueKey('deal-$dealId'),
                  dealId: dealId,
                  expectedCampaignId: _campaignId,
                  isCreator: false,
                ),
              ),
              child: const Text('Open Chat'),
            ),
          ],
        ],
      ),
    );
  }

  String _compactNumber(Object? value) {
    final count = num.tryParse(value?.toString() ?? '');
    if (count == null) return '—';
    if (count >= 1000000) return '${(count / 1000000).toStringAsFixed(1)}M';
    if (count >= 1000) {
      final formatted = (count / 1000).toStringAsFixed(count >= 10000 ? 0 : 1);
      return '${formatted.replaceAll(RegExp(r'\.0$'), '')}K';
    }
    return count.toInt().toString();
  }

  String _formatMetric(Object? value) {
    final metric = num.tryParse(value?.toString() ?? '');
    return metric == null ? '—' : metric.toString();
  }
}
