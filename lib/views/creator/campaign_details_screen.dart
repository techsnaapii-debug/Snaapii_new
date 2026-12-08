import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:snaapii/widgets/app_back_icon.dart';

import '../../services/auth_api.dart';
import '../../services/collaboration_api.dart';
import '../../services/creator_application_receipts.dart';
import '../../services/home_api.dart';
import '../shared/campaign_sample_video.dart';
import '../../services/saved_campaigns.dart';
import '../../widgets/custom_button.dart';

class CampaignDetailsScreen extends StatefulWidget {
  final Map<String, dynamic>? campaign;
  final String? category;
  final String? imagePath;
  final String? followers;
  final String? reel;
  final String? story;
  final String? post;
  final int? campaignId;
  final String? description;

  const CampaignDetailsScreen({
    super.key,
    this.campaign,
    this.category,
    this.imagePath,
    this.followers,
    this.reel,
    this.story,
    this.post,
    this.campaignId,
    this.description,
  });

  @override
  State<CampaignDetailsScreen> createState() => _CampaignDetailsScreenState();
}

class _CampaignDetailsScreenState extends State<CampaignDetailsScreen> {
  bool _isSaved = false;
  bool _applying = false;
  String? _applicationStatus;
  bool get _hasApplied => _applicationStatus != null;
  bool _saving = false;

  Map<String, dynamic> get _campaign => widget.campaign ?? const {};

  Object? get _campaignId =>
      _campaign['id'] ?? _campaign['campaign_id'] ?? widget.campaignId;

  String _text(Object? value, {String fallback = '—'}) {
    final text = value?.toString().trim();
    return text == null || text.isEmpty || text.toLowerCase() == 'null'
        ? fallback
        : text;
  }

  int _count(Object? value) => int.tryParse(value?.toString() ?? '') ?? 0;

  @override
  void initState() {
    super.initState();
    final status =
        (_campaign['application_status'] ??
                _campaign['creator_application_status'])
            ?.toString()
            .trim()
            .toLowerCase();
    if (const {
      'pending',
      'approved',
      'rejected',
      'completed',
    }.contains(status)) {
      _applicationStatus = status;
    } else if (_campaign['deal_id'] != null ||
        (_campaign['deal_status']?.toString().trim().isNotEmpty ?? false)) {
      _applicationStatus = 'applied';
    } else if (_campaign['application_id'] != null) {
      _applicationStatus = 'applied';
    } else {
      _loadApplicationReceipt();
    }
    _loadSavedState();
  }

  Future<String?> _applicationReceiptKey() async {
    final prefix = await CreatorApplicationReceipts.prefix();
    final campaignId = _campaignId;
    if (prefix == null || campaignId == null) return null;
    return '$prefix$campaignId';
  }

  Future<void> _loadApplicationReceipt() async {
    try {
      final key = await _applicationReceiptKey();
      if (key == null) return;
      final applied = await CreatorApplicationReceipts.contains(key);
      if (mounted && applied && !_hasApplied) {
        setState(() => _applicationStatus = 'applied');
      }
    } on PlatformException {
      // The backend still checks whether the creator already applied.
    }
  }

  Future<void> _saveApplicationReceipt(String? key) async {
    if (key == null) return;
    try {
      await CreatorApplicationReceipts.save(key, _campaign);
    } on PlatformException {
      // The successful application remains on the server.
    }
  }

  String get _applyLabel => switch (_applicationStatus) {
    'pending' => 'Application pending',
    'rejected' => 'Application rejected',
    'approved' || 'completed' => 'Application approved',
    'applied' => 'Applied',
    _ => 'Apply',
  };

  Future<void> _loadSavedState() async {
    final id = _campaignId;
    if (id == null) return;
    try {
      final saved = await SavedCampaigns.contains(id);
      if (mounted) setState(() => _isSaved = saved);
    } on ApiException {
      // The details can still be viewed if local saved state is unavailable.
    }
  }

  Future<void> _toggleSaved() async {
    if (!await AuthApi.hasActiveSession() || !mounted) return;
    final id = _campaignId;
    if (id == null || _saving) return;
    setState(() => _saving = true);
    try {
      final saved = await SavedCampaigns.toggle(id);
      if (mounted) setState(() => _isSaved = saved);
    } on ApiException catch (error) {
      if (mounted) _notice(error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _apply() async {
    if (!await AuthApi.hasActiveSession() || !mounted) return;
    final id = int.tryParse(_campaignId?.toString() ?? '');
    if (id == null) {
      _notice('This campaign is missing its backend ID.');
      return;
    }
    if (_applying || _hasApplied) return;
    setState(() => _applying = true);
    try {
      final receiptKey = await _applicationReceiptKey();
      await CollaborationApi.applyToCampaign(campaignId: id);
      await _saveApplicationReceipt(receiptKey);
      if (!mounted) return;
      setState(() => _applicationStatus = 'pending');
      await _showApplicationSentDialog();
    } on ApiException catch (error) {
      if (mounted) _notice(error.message);
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  Future<void> _showApplicationSentDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 40),
        child: Container(
          width: 320,
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: const BoxDecoration(
                  color: Color(0xFFE5FFE9),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: const BoxDecoration(
                    color: Color(0xFF4BCB7A),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: Colors.white,
                    size: 42,
                    weight: 3,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Application Sent!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: Colors.black,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Your application is pending brand approval.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  height: 1.35,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 42,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.black,
                    side: const BorderSide(color: Color(0xFF6B4EFF)),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  child: const Text('Okay'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String get _campaignTitle =>
      _text(_campaign['campaign_name'], fallback: 'Campaign');

  String get _displayCategory =>
      _text(_campaign['influencer_category'] ?? widget.category, fallback: '—');

  String? get _displayImage {
    final value = _campaign['campaign_image'] ?? widget.imagePath;
    if (value == null) return null;
    final raw = value.toString();
    if (raw.startsWith('assets/')) return raw;
    return HomeApi.campaignImageUrl(raw);
  }

  String get _daysRemaining {
    final raw = _campaign['deadline']?.toString();
    final deadline = raw == null ? null : DateTime.tryParse(raw);
    if (deadline == null) return '— days';
    final today = DateTime.now();
    final date = DateTime(deadline.year, deadline.month, deadline.day);
    final currentDate = DateTime(today.year, today.month, today.day);
    final days = date.difference(currentDate).inDays;
    return days < 0 ? 'Expired' : '$days days';
  }

  String get _budget {
    final value = _campaign['budget_per_influencer'];
    if (value == null) return '—';
    final amount = num.tryParse(value.toString());
    if (amount == null) return '—';
    return amount % 1 == 0 ? '₹${amount.toInt()}' : '₹$amount';
  }

  String get _ageRequirement {
    final from = _campaign['age_from']?.toString();
    final to = _campaign['age_to']?.toString();
    final age = _campaign['age']?.toString();
    if (age != null && age.trim().isNotEmpty) return age;
    if (from != null && from.isNotEmpty && to != null && to.isNotEmpty) {
      return 'Age $from-$to';
    }
    return 'Any age';
  }

  String get _genderRequirement {
    final value =
        _campaign['gender_name'] ?? _campaign['gender'] ?? _campaign['genders'];
    if (value is List) return value.isEmpty ? 'All' : value.join(' / ');
    if (value != null && value.toString().trim().isNotEmpty) {
      return value.toString();
    }
    return _campaign['gender_id'] == null ? 'All' : '—';
  }

  int? get _applicationsCount {
    for (final key in const [
      'applications_count',
      'application_count',
      'applied_count',
      'influencers_applied',
      'creator_applied_count',
    ]) {
      final value = _campaign[key];
      if (value != null) return int.tryParse(value.toString());
    }
    return null;
  }

  int get _creatorGoal => _count(_campaign['number_of_influencers']);

  @override
  Widget build(BuildContext context) {
    final imageUrl = _displayImage;
    final reels = _count(_campaign['reels'] ?? widget.reel);
    final stories = _count(_campaign['stories'] ?? widget.story);
    final posts = _count(_campaign['posts'] ?? widget.post);
    final minimumFollowers = _text(
      _campaign['minimum_followers'] ?? widget.followers,
      fallback: '—',
    );
    final description = _text(
      _campaign['description'] ?? widget.description,
      fallback: 'No campaign description provided.',
    );
    final applicationCount = _applicationsCount;
    final progress = applicationCount == null || _creatorGoal == 0
        ? null
        : (applicationCount / _creatorGoal).clamp(0.0, 1.0).toDouble();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              children: [
                const SizedBox(height: 37),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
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
                ),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Column(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF9F6FF),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFFD6C8FF),
                              width: 1.5,
                            ),
                          ),
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: SizedBox(
                                  height: 150,
                                  width: double.infinity,
                                  child: imageUrl == null
                                      ? const ColoredBox(
                                          color: Color(0xFFEDE8FF),
                                          child: Icon(
                                            Icons.campaign_outlined,
                                            size: 54,
                                            color: Color(0xFF9E8EFE),
                                          ),
                                        )
                                      : imageUrl.startsWith('assets/')
                                      ? Image.asset(imageUrl, fit: BoxFit.cover)
                                      : Image.network(
                                          imageUrl,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) =>
                                              const ColoredBox(
                                                color: Color(0xFFEDE8FF),
                                                child: Icon(
                                                  Icons.campaign_outlined,
                                                  size: 54,
                                                  color: Color(0xFF9E8EFE),
                                                ),
                                              ),
                                        ),
                                ),
                              ),
                              CampaignSampleVideo(
                                url: _campaign['sample_video'],
                              ),
                              const SizedBox(height: 10),
                              const Center(
                                child: Text(
                                  'Campaign Details',
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF9E8EFE),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      _campaignTitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                                  _infoChip(
                                    Icons.calendar_month_outlined,
                                    _daysRemaining,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _infoChip(
                                Icons.payments_outlined,
                                'Per Creator  $_budget',
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Deliverable',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _deliverableCard(reels, stories, posts),
                              const SizedBox(height: 14),
                              const Text(
                                'Influencer Requirements',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF9E8EFE),
                                ),
                              ),
                              const SizedBox(height: 8),
                              _requirementsCard(
                                minimumFollowers,
                                _ageRequirement,
                                _genderRequirement,
                              ),
                              if (progress != null) ...[
                                const SizedBox(height: 14),
                                Text(
                                  'Influencer Applied: $applicationCount/$_creatorGoal',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF9E8EFE),
                                  ),
                                ),
                                const SizedBox(height: 7),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: progress,
                                    minHeight: 8,
                                    backgroundColor: const Color(0xFFEDE8FF),
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                          Color(0xFF9E8EFE),
                                        ),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '$applicationCount of $_creatorGoal influencers found',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 11,
                                    color: Color(0xFF8E8E93),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Center(
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      const TextSpan(
                                        text: 'Category : ',
                                        style: TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF9E8EFE),
                                        ),
                                      ),
                                      TextSpan(
                                        text: _displayCategory,
                                        style: const TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFD6C8FF)),
                          ),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'About Campaign',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF9E8EFE),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                description,
                                style: const TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 13,
                                  height: 1.5,
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CustomButton(
                        text: _isSaved ? 'Saved' : 'Save',
                        isGradient: false,
                        backgroundColor: Colors.white,
                        borderColor: const Color(0xFFD6C8FF),
                        textColor: Colors.black,
                        width: double.infinity,
                        onTap: _saving ? () {} : _toggleSaved,
                      ),
                      const SizedBox(height: 10),
                      CustomButton(
                        text: _applying ? 'Applying...' : _applyLabel,
                        isGradient: !_hasApplied,
                        backgroundColor: _hasApplied
                            ? const Color(0xFFEDE8FF)
                            : Colors.white,
                        textColor: _hasApplied
                            ? const Color(0xFF6B4EFF)
                            : Colors.white,
                        width: double.infinity,
                        onTap: _applying || _hasApplied ? () {} : _apply,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: const Color(0xFFEBE8FC),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 21, color: const Color(0xFF9E8EFE)),
      ),
      const SizedBox(width: 8),
      Text(
        label,
        style: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: Colors.black,
        ),
      ),
    ],
  );

  Widget _deliverableCard(int reels, int stories, int posts) {
    final items = <(IconData, String)>[];
    if (reels > 0) items.add((Icons.movie_outlined, 'Reel $reels'));
    if (stories > 0) items.add((Icons.play_circle_outline, 'Story $stories'));
    if (posts > 0) items.add((Icons.camera_alt_outlined, 'Post $posts'));
    if (items.isEmpty) {
      return const Text(
        'No deliverables specified.',
        style: TextStyle(fontFamily: 'Poppins', fontSize: 12),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFEDE8FF),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0)
              const SizedBox(
                height: 42,
                child: VerticalDivider(color: Color(0xFFB8A8FF), thickness: 1),
              ),
            Expanded(
              child: Column(
                children: [
                  Icon(items[index].$1, color: const Color(0xFF6B4EFF)),
                  const SizedBox(height: 4),
                  Text(
                    items[index].$2,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2D007C),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _requirementsCard(String followers, String age, String gender) {
    final items = <(IconData, String)>[
      (Icons.person_outline_rounded, followers),
      (Icons.accessibility_new_rounded, age),
      (Icons.people_alt_outlined, gender),
    ];
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFEDE8FF),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0)
              const SizedBox(
                height: 42,
                child: VerticalDivider(color: Color(0xFFB8A8FF), thickness: 1),
              ),
            Expanded(
              child: Column(
                children: [
                  Icon(items[index].$1, color: const Color(0xFF6B4EFF)),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      items[index].$2,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2D007C),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
