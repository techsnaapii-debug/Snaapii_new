import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../services/auth_api.dart';
import '../../services/home_api.dart';
import '../../services/search_api.dart';
import 'campaign_details_screen.dart';

class CreatorSearchScreen extends StatefulWidget {
  const CreatorSearchScreen({super.key});

  @override
  State<CreatorSearchScreen> createState() => _CreatorSearchScreenState();
}

class _CreatorSearchScreenState extends State<CreatorSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  int _selectedCategoryIndex = 0;

  static const _categories = ['High Budget', 'Lifestyle', 'Tech'];
  Timer? _debounce;
  int _requestId = 0;
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>>? _availableCampaigns;
  List<Map<String, dynamic>> _campaigns = [];
  List<Map<String, dynamic>> _brands = [];

  @override
  void initState() {
    super.initState();
    _loadResults('', _requestId);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _search(String value, {bool immediately = false}) {
    _debounce?.cancel();
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    final query = value.trim();
    if (immediately || query.isEmpty) {
      _loadResults(query, requestId);
    } else {
      _debounce = Timer(
        const Duration(milliseconds: 350),
        () => _loadResults(query, requestId),
      );
    }
  }

  Future<void> _loadResults(String query, int requestId) async {
    try {
      final results = query.isEmpty
          ? [
              _availableCampaigns ?? await HomeApi.creatorCampaigns(),
              <Map<String, dynamic>>[],
            ]
          : await Future.wait([
              SearchApi.campaigns(query),
              SearchApi.brands(query),
            ]);
      if (!mounted || requestId != _requestId) return;
      if (query.isEmpty) _availableCampaigns = results[0];
      final availableById = {
        for (final campaign in _availableCampaigns ?? [])
          _campaignId(campaign): campaign,
      }..remove(null);
      final campaigns = results[0]
          .where((campaign) {
            final status = campaign['status']?.toString().trim().toLowerCase();
            return status == null ||
                status == 'approved' ||
                status == 'published';
          })
          .map((campaign) {
            return <String, dynamic>{
              ...?availableById[_campaignId(campaign)],
              for (final entry in campaign.entries)
                if (entry.value != null) entry.key: entry.value,
            };
          })
          .toList();
      for (final campaign
          in _availableCampaigns ?? const <Map<String, dynamic>>[]) {
        if (!results[1].any((brand) => _matchesBrand(campaign, brand))) {
          continue;
        }
        final id = _campaignId(campaign);
        if (id != null && !campaigns.any((item) => _campaignId(item) == id)) {
          campaigns.add(campaign);
        }
      }
      setState(() {
        _campaigns = campaigns;
        _brands = results[1];
        _loading = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = error is ApiException
            ? error.message
            : 'Could not load search results.';
        _loading = false;
      });
    }
  }

  String? _campaignId(Map<String, dynamic> campaign) =>
      (campaign['campaign_id'] ?? campaign['id'])?.toString();

  String? _brandName(Map<String, dynamic> brand) =>
      (brand['brand_name'] ??
              brand['company_name'] ??
              brand['name'] ??
              brand['first_name'])
          ?.toString();

  bool _matchesBrand(
    Map<String, dynamic> campaign,
    Map<String, dynamic> brand,
  ) {
    final owner = (campaign['brand_user_id'] ?? campaign['user_id'])
        ?.toString();
    final brandId =
        (brand['brand_user_id'] ?? brand['user_id'] ?? brand['brand_id'])
            ?.toString();
    final campaignBrand = campaign['brand_name']
        ?.toString()
        .trim()
        .toLowerCase();
    return (owner != null && owner == brandId) ||
        (campaignBrand != null &&
            campaignBrand == _brandName(brand)?.trim().toLowerCase());
  }

  num? _budget(Map<String, dynamic> item) =>
      num.tryParse(item['budget_per_influencer']?.toString() ?? '');

  @override
  Widget build(BuildContext context) {
    final category = _categories[_selectedCategoryIndex].toLowerCase();
    final campaigns = _campaigns.where((campaign) {
      final value = (campaign['influencer_category'] ?? campaign['category'])
          ?.toString()
          .toLowerCase();
      return _selectedCategoryIndex == 0 ||
          (value?.contains(category) ?? false);
    }).toList();
    if (_selectedCategoryIndex == 0) {
      campaigns.sort((a, b) => (_budget(b) ?? 0).compareTo(_budget(a) ?? 0));
    }
    final brands = _selectedCategoryIndex == 0
        ? _brands
              .where(
                (brand) => !campaigns.any((item) => _matchesBrand(item, brand)),
              )
              .toList()
        : const <Map<String, dynamic>>[];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  const SizedBox(height: 10),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: CreatorSearchBar(
                      controller: _searchController,
                      onChanged: _search,
                      onSubmitted: (query) => _search(query, immediately: true),
                    ),
                  ),
                  const SizedBox(height: 39),

                  // Filter Categories Bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Container(
                      height: 41,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: const Color(0xFFD8C7FF),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: List.generate(_categories.length, (index) {
                          final isSelected = _selectedCategoryIndex == index;
                          return Expanded(
                            child: GestureDetector(
                              onTap: () {
                                setState(() {
                                  _selectedCategoryIndex = index;
                                });
                              },
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFF7C3AED)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  _categories[index],
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 13.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.black87,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),

                  const SizedBox(height: 7),
                  Expanded(
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : _error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_error!, textAlign: TextAlign.center),
                                  TextButton(
                                    onPressed: () => _search(
                                      _searchController.text,
                                      immediately: true,
                                    ),
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : campaigns.isEmpty && brands.isEmpty
                        ? const Center(child: Text('No results found'))
                        : ListView.separated(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: campaigns.length + brands.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              if (index < campaigns.length) {
                                return _buildCampaignCard(campaigns[index]);
                              }
                              return _resultHeader(
                                brands[index - campaigns.length],
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _resultHeader(Map<String, dynamic> item, {String? campaignName}) {
    final standalone = campaignName == null;
    final name = standalone
        ? _brandName(item) ?? 'Brand'
        : campaignName.trim().isEmpty
        ? 'Campaign'
        : campaignName.trim();
    final logo = HomeApi.mediaUrl(
      item['brand_logo'] ??
          item['logo_url'] ??
          item['profile_image'] ??
          item['profile_picture_url'] ??
          item['profile_image_url'],
    );
    final placeholder = const Icon(
      Icons.business_outlined,
      color: Colors.white,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFD3B5F8),
        borderRadius: standalone ? BorderRadius.circular(10) : null,
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: const Color(0xFF714DA3),
            child: logo == null
                ? placeholder
                : ClipOval(
                    child: Image.network(
                      logo,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => placeholder,
                    ),
                  ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              name,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCampaignCard(Map<String, dynamic> item) {
    final applied = int.tryParse(
      (item['applications_count'] ??
              item['application_count'] ??
              item['applied_count'] ??
              item['influencers_applied'] ??
              item['creator_applied_count'])
          .toString(),
    );
    final total = int.tryParse(
      (item['number_of_influencers'] ?? '').toString(),
    );
    final progress = applied != null && total != null && total > 0
        ? (applied / total).clamp(0.0, 1.0)
        : null;
    final deliverables = [
      if (_positiveCount(item['reels'])) 'Reel',
      if (_positiveCount(item['stories'])) 'Story',
      if (_positiveCount(item['posts'])) 'Post',
    ].join(' / ');
    final budget = _budget(item);
    final amount = budget == null
        ? '—'
        : '₹ ${budget.toStringAsFixed(budget % 1 == 0 ? 0 : 2)}';
    final deadline = DateTime.tryParse(item['deadline']?.toString() ?? '');
    final now = DateTime.now();
    final days = deadline == null
        ? null
        : DateTime.utc(
            deadline.year,
            deadline.month,
            deadline.day,
          ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
    final daysLeft = switch (days) {
      null => 'No deadline',
      < 0 => 'Closed',
      0 => 'Due today',
      1 => '1 day left',
      _ => '$days days left',
    };
    final brand = _brands
        .where((brand) => _matchesBrand(item, brand))
        .firstOrNull;

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFF6F0FD),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFC9C2D1)),
      ),
      child: Column(
        children: [
          _resultHeader({
            ...?brand,
            ...item,
          }, campaignName: item['campaign_name']?.toString() ?? ''),

          // Divider
          const Divider(height: 1, color: Color(0xFFE2D9FF), thickness: 1.2),

          // Campaign Details Subheader
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8.0),
            child: Center(
              child: Text(
                'Campaign Details',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ),
          ),

          const Divider(height: 1, color: Color(0xFFE2D9FF), thickness: 1.2),

          // Details Grid (Row 1: Reel & Amount | Days Left)
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        if (deliverables.isNotEmpty) ...[
                          Flexible(
                            child: Text(
                              deliverables,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          amount,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const VerticalDivider(
                  width: 1,
                  color: Color(0xFFE2D9FF),
                  thickness: 1.2,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.access_time,
                          size: 15,
                          color: Colors.black87,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          daysLeft,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: Color(0xFFE2D9FF), thickness: 1.2),

          // Details Grid (Row 2: Applicant Status | Action Button)
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Applicant Status',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.person,
                              size: 14,
                              color: Color(0xFF7C3AED),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              applied == null
                                  ? 'Count unavailable'
                                  : total == null || total <= 0
                                  ? '$applied Applied'
                                  : '$applied/$total Applied',
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.black,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (progress != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 6,
                              backgroundColor: const Color(0xFFE9D5FF),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Color(0xFF7C3AED),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const VerticalDivider(
                  width: 1,
                  color: Color(0xFFE2D9FF),
                  thickness: 1.2,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        const Text(
                          'Action Button',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: _campaignId(item) == null
                              ? null
                              : () async {
                                  if (!await AuthApi.validateStoredSession() ||
                                      !mounted) {
                                    return;
                                  }
                                  Get.to(
                                    () => CampaignDetailsScreen(campaign: item),
                                  );
                                },
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            height: 36,
                            decoration: BoxDecoration(
                              color: const Color(0xFF7C3AED),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: const Center(
                              child: Text(
                                'View Details',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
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
    );
  }

  bool _positiveCount(Object? value) =>
      (num.tryParse(value?.toString() ?? '') ?? 0) > 0;
}

class CreatorSearchBar extends StatelessWidget {
  const CreatorSearchBar({
    super.key,
    this.onTap,
    this.controller,
    this.onChanged,
    this.onSubmitted,
  });

  final VoidCallback? onTap;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(12));
    const hintStyle = TextStyle(fontSize: 15, color: Color(0xFF9E9E9E));
    return Material(
      color: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: Color(0xFFBD97F0)),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: SizedBox(
          height: 47,
          child: Row(
            children: [
              const SizedBox(width: 22),
              const Icon(Icons.search, color: Color(0xFF797375), size: 21),
              const SizedBox(width: 6),
              Expanded(
                child: onTap != null
                    ? const Text('Search', style: hintStyle)
                    : TextField(
                        controller: controller,
                        onChanged: onChanged,
                        onSubmitted: onSubmitted,
                        textInputAction: TextInputAction.search,
                        style: const TextStyle(
                          fontSize: 15,
                          color: Colors.black,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Search',
                          hintStyle: hintStyle,
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.only(right: 16),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
