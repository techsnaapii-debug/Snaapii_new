import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:snaapii/widgets/app_back_icon.dart';

import '../../../models/deal_message_preview.dart';
import '../../../services/auth_api.dart';
import '../../../services/collaboration_api.dart';
import '../../../services/home_api.dart';
import '../../../services/creator_application_receipts.dart';
import '../../../services/profile_api.dart';
import '../../../services/saved_campaigns.dart';
import '../../../services/search_api.dart';
import '../../../widgets/chat_avatar.dart';
import '../../creator/campaign_details_screen.dart';
import '../../shared/role_navigation.dart';
import '../../creator/creator_home_screen.dart';
import '../../creator/explore_screen.dart';
import '../../shared/deals_screen.dart';
import '../ai/ai_screen.dart';
import '../my_campaign/home_screen.dart';
import '../my_campaign/my_campaign_screen.dart';

class ChatScreen3 extends StatefulWidget {
  const ChatScreen3({
    super.key,
    required this.isCreator,
    this.campaignId,
    this.campaignName,
    this.applicationStatus,
    this.showCreatorCampaigns = false,
  }) : _initialFilter = null;

  const ChatScreen3._brandCampaign(
    this._initialFilter, {
    super.key,
    required this.campaignId,
    required this.campaignName,
  }) : isCreator = false,
       applicationStatus = null,
       showCreatorCampaigns = false;
  final bool isCreator;
  final int? campaignId;
  final String? campaignName;
  final String? applicationStatus;
  final bool showCreatorCampaigns;
  final _ChatFilter? _initialFilter;

  @override
  State<ChatScreen3> createState() => _ChatScreen3State();
}

enum _ChatFilter { all, active, unread, complete }

enum _CampaignTab { applied, selected, pending, saved }

class _ChatScreen3State extends State<ChatScreen3> {
  late _ChatFilter _filter;
  bool get _isCreator => widget.isCreator;
  bool get _isCampaignList =>
      widget.campaignId == null && (!_isCreator || widget.showCreatorCampaigns);
  bool get _isCreatorCampaignList => _isCreator && _isCampaignList;
  bool get _isBrandInbox => !_isCreator && widget.campaignId == null;
  bool get _showBottomNavigation =>
      widget.campaignId == null && !_isCreatorCampaignList;
  _CampaignTab _campaignTab = _CampaignTab.applied;
  List<Map<String, dynamic>> _creatorCampaigns = const [];
  Set<String> _savedCampaignIds = const {};
  Map<int, List<Map<String, dynamic>>> _creatorDealsByCampaign = const {};
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _deals = const [];
  Map<int, Map<String, dynamic>> _campaignPhotoData = const {};
  final _partnerPhotoLookups = <String, Future<Map<String, dynamic>>>{};

  @override
  void initState() {
    super.initState();
    _filter =
        widget._initialFilter ??
        (_isCreator || _isBrandInbox ? _ChatFilter.all : _ChatFilter.active);
    _loadDeals();
  }

  Future<void> _loadDeals() async {
    setState(() {
      _partnerPhotoLookups.clear();
      _loading = true;
      _error = null;
    });
    try {
      if (_isCreatorCampaignList) {
        await _loadCreatorCampaigns();
        return;
      }
      final deals = await CollaborationApi.deals(
        includeUnreadCounts: true,
        campaignId: widget.campaignId,
      );
      if (!mounted) return;
      final scopedDeals = deals.where((deal) {
        final id = int.tryParse((deal['deal_id'] ?? deal['id']).toString());
        final campaignId = _campaignId(deal);
        return id != null &&
            id > 0 &&
            campaignId != null &&
            (widget.campaignId == null || campaignId == widget.campaignId);
      }).toList();
      setState(() {
        _deals = scopedDeals;
        _loading = false;
      });
      if (_isCreator &&
          scopedDeals.any(
            (deal) => ChatAvatar.brandPhotos(deal).whereType<String>().isEmpty,
          )) {
        try {
          final campaigns = await HomeApi.creatorCampaigns();
          if (mounted && identical(_deals, scopedDeals)) {
            setState(
              () => _campaignPhotoData = {
                for (final campaign in campaigns)
                  ?int.tryParse('${campaign['campaign_id'] ?? campaign['id']}'):
                      campaign,
              },
            );
          }
        } on ApiException {
          // Keep the loaded conversations visible when artwork is unavailable.
        }
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadCreatorCampaigns() async {
    String? dealsError;
    final results = await Future.wait<Object>([
      CollaborationApi.deals(includeUnreadCounts: true).onError<ApiException>((
        error,
        _,
      ) {
        dealsError = error.message;
        return const <Map<String, dynamic>>[];
      }),
      HomeApi.creatorCampaigns().onError<ApiException>(
        (_, _) => const <Map<String, dynamic>>[],
      ),
      CreatorApplicationReceipts.all().onError<PlatformException>(
        (_, _) => <int, Map<String, dynamic>>{},
      ),
      SavedCampaigns.all()
          .onError<PlatformException>((_, _) => <String>{})
          .onError<ApiException>((_, _) => <String>{}),
    ]);
    if (!mounted) return;
    final deals = results[0] as List<Map<String, dynamic>>;
    final available = results[1] as List<Map<String, dynamic>>;
    final receipts = results[2] as Map<int, Map<String, dynamic>>;
    final saved = results[3] as Set<String>;
    final cards = <int, Map<String, dynamic>>{
      for (final entry in receipts.entries)
        entry.key: {
          ...entry.value,
          'campaign_id': entry.key,
          'has_application': true,
        },
    };
    final dealsByCampaign = <int, List<Map<String, dynamic>>>{};
    for (final deal in deals) {
      final id = _campaignId(deal);
      final dealId = int.tryParse(
        (deal['deal_id'] ?? deal['id'])?.toString() ?? '',
      );
      if (id == null || dealId == null || dealId <= 0) continue;
      dealsByCampaign.putIfAbsent(id, () => []).add(deal);
      cards[id] = {
        ...?cards[id],
        for (final field in const [
          'campaign_name',
          'campaign_code',
          'campaign_image',
          'brand_name',
          'deadline',
          'reels',
          'stories',
          'posts',
          'applications_count',
        ])
          if (deal[field] != null) field: deal[field],
        'campaign_id': id,
        'has_application': true,
        'has_deal': true,
        'application_status': deal['deal_status'] == 'completed'
            ? 'completed'
            : 'approved',
      };
    }
    for (final campaign in available) {
      final id = int.tryParse(
        (campaign['campaign_id'] ?? campaign['id'])?.toString() ?? '',
      );
      if (id == null || id <= 0) continue;
      final status =
          (campaign['application_status'] ??
                  campaign['creator_application_status'])
              ?.toString()
              .trim()
              .toLowerCase();
      final hasApplication =
          campaign['application_id'] != null ||
          const {
            'pending',
            'approved',
            'rejected',
            'completed',
          }.contains(status);
      final dealId = int.tryParse(campaign['deal_id']?.toString() ?? '');
      final hasDeal = (dealId ?? 0) > 0;
      if (!hasApplication &&
          !hasDeal &&
          !cards.containsKey(id) &&
          !saved.contains('$id')) {
        continue;
      }
      cards[id] = {
        ...?cards[id],
        for (final field in campaign.entries)
          if (field.value != null) field.key: field.value,
        'campaign_id': id,
        if (hasApplication || hasDeal) 'has_application': true,
        if (hasDeal) 'has_deal': true,
        if (status != null && status.isNotEmpty)
          'application_status': status
        else if (hasDeal && cards[id]?['has_deal'] != true)
          'application_status': campaign['deal_status'] == 'completed'
              ? 'completed'
              : 'approved',
      };
    }
    setState(() {
      _creatorCampaigns = cards.values.toList();
      _savedCampaignIds = saved;
      _creatorDealsByCampaign = dealsByCampaign;
      if (cards.isEmpty) _error = dealsError;
    });
  }

  int? _campaignId(Map<String, dynamic> deal) {
    final id = int.tryParse(
      (deal['campaign_id'] ?? deal['campaignId'] ?? '').toString(),
    );
    return id != null && id > 0 ? id : null;
  }

  String _campaignName(Map<String, dynamic> deal) {
    final name = deal['campaign_name']?.toString().trim();
    return name == null || name.isEmpty ? 'Campaign' : name;
  }

  Future<Map<String, dynamic>>? _brandPhotoLookup(
    Object? id,
    String? name,
    Iterable<String?> photos,
  ) {
    final userId = id?.toString().trim();
    if (userId == null ||
        userId.isEmpty ||
        name == null ||
        name.isEmpty ||
        photos.whereType<String>().isNotEmpty) {
      return null;
    }
    return _partnerPhotoLookups.putIfAbsent(
      userId,
      () => SearchApi.brandById(
        userId,
        name: name,
      ).onError<ApiException>((_, _) => const <String, dynamic>{}),
    );
  }

  Future<Map<String, dynamic>>? _creatorPhotoLookup(
    Map<String, dynamic> deal,
    Iterable<String?> photos,
  ) {
    final creatorId = deal['creator_user_id']?.toString().trim();
    if (creatorId == null ||
        creatorId.isEmpty ||
        photos.whereType<String>().isNotEmpty) {
      return null;
    }
    return _partnerPhotoLookups.putIfAbsent(
      creatorId,
      () => ProfileApi.creatorById(
        creatorId,
      ).onError<ApiException>((_, _) => const <String, dynamic>{}),
    );
  }

  List<Map<String, dynamic>> get _visibleDeals {
    switch (_filter) {
      case _ChatFilter.all:
        return _deals;
      case _ChatFilter.active:
        return _deals.where((deal) {
          final status = deal['deal_status']?.toString().toLowerCase();
          return status != 'completed' && status != 'rejected';
        }).toList();
      case _ChatFilter.unread:
        return _deals.where((deal) {
          final unread = int.tryParse(deal['unread_count']?.toString() ?? '0');
          return unread != null && unread > 0;
        }).toList();
      case _ChatFilter.complete:
        return _deals
            .where(
              (deal) =>
                  deal['deal_status']?.toString().toLowerCase() == 'completed',
            )
            .toList();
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
        resizeToAvoidBottomInset: true,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SizedBox.expand(
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: MediaQuery.paddingOf(context).top + 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: SizedBox(
                          height: 42,
                          child: Row(
                            children: [
                              if (!_isBrandInbox)
                                SizedBox(
                                  width: 26,
                                  child: IconButton(
                                    tooltip: 'Back',
                                    onPressed: _back,
                                    padding: EdgeInsets.zero,
                                    icon: const AppBackIcon(),
                                  ),
                                ),
                              if (!_isBrandInbox) const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  widget.campaignName ??
                                      (_isCreatorCampaignList
                                          ? 'Campaign Management'
                                          : 'Chat'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 24,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF6B4EFF),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_isCreatorCampaignList) ...[
                        const SizedBox(height: 23),
                        _buildCampaignTabs(),
                      ],
                      if (!_isCreatorCampaignList) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 40,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            children: [
                              if (_isCreator || _isBrandInbox)
                                _buildFilterChip('All', _ChatFilter.all),
                              _buildFilterChip('Active', _ChatFilter.active),
                              _buildFilterChip('Unread', _ChatFilter.unread),
                              _buildFilterChip(
                                'Completed',
                                _ChatFilter.complete,
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 19),
                      Expanded(child: _buildInbox()),
                      if (_showBottomNavigation) const SizedBox(height: 100),
                    ],
                  ),

                  if (_showBottomNavigation)
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      height: 90,
                      child: Container(color: Colors.white),
                    ),

                  if (_showBottomNavigation) _buildBottomNavigationBar(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInbox() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              TextButton(onPressed: _loadDeals, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    if (_isCreatorCampaignList) return _buildCreatorCampaignList();
    if (_isCampaignList) return _buildCampaignList();
    final deals = _visibleDeals;
    if (deals.isEmpty) {
      final message = switch (_filter) {
        _ChatFilter.all => switch (widget.applicationStatus) {
          'pending' =>
            'Your application is awaiting approval. Chat opens once the brand approves it.',
          'rejected' => 'Your application was rejected.',
          _ => 'No conversations yet.',
        },
        _ChatFilter.active => 'No active conversations.',
        _ChatFilter.unread =>
          _deals.isNotEmpty &&
                  _deals.every((deal) => deal['unread_count'] == null)
              ? 'Unread counts are unavailable.'
              : 'No unread conversations.',
        _ChatFilter.complete => 'No completed conversations.',
      };
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 110),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(message, textAlign: TextAlign.center),
          ),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: _loadDeals,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        itemCount: deals.length,
        itemBuilder: (context, index) => Column(
          children: [
            _buildDealItem(deals[index]),
            const Divider(color: Color(0xFFE9DDFE), height: 1, thickness: 1),
          ],
        ),
      ),
    );
  }

  Widget _buildCampaignTabs() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Container(
      height: 40,
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFD9C5F7), width: 1.5),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          for (final tab in _CampaignTab.values)
            Expanded(
              child: Semantics(
                selected: tab == _campaignTab,
                button: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => setState(() => _campaignTab = tab),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tab == _campaignTab
                          ? const Color(0xFF7B31F2)
                          : null,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Text(
                      '${tab.name[0].toUpperCase()}${tab.name.substring(1)}',
                      style: TextStyle(
                        fontSize: 14,
                        color: tab == _campaignTab
                            ? Colors.white
                            : const Color(0xFFA475EE),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _buildCreatorCampaignList() {
    final campaigns = _creatorCampaigns.where((campaign) {
      final status = campaign['application_status'];
      return switch (_campaignTab) {
        _CampaignTab.applied => campaign['has_application'] == true,
        _CampaignTab.selected => const {
          'approved',
          'completed',
        }.contains(status),
        _CampaignTab.pending => status == 'pending',
        _CampaignTab.saved => _savedCampaignIds.contains(
          campaign['campaign_id'].toString(),
        ),
      };
    }).toList();
    return RefreshIndicator(
      onRefresh: _loadDeals,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        separatorBuilder: (_, _) =>
            const Divider(color: Color(0xFFE9DDFE), height: 1, thickness: 1),
        itemCount: campaigns.isEmpty ? 1 : campaigns.length,
        itemBuilder: (context, index) {
          if (campaigns.isEmpty) {
            return Padding(
              padding: const EdgeInsets.only(top: 100),
              child: Text(
                'No ${_campaignTab.name} campaigns yet.',
                textAlign: TextAlign.center,
              ),
            );
          }
          final campaign = campaigns[index];
          final id = _campaignId(campaign)!;
          final title = _campaignName(campaign);
          final status = campaign['application_status']?.toString();
          final deals = _creatorDealsByCampaign[id] ?? [];
          final (latestDeal, preview) = _latestConversation(deals);
          final unread = _unreadTotal(deals);
          final brand =
              (campaign['brand_name'] ?? latestDeal?['brand_name'])
                  ?.toString()
                  .trim() ??
              '';
          final brandPhotos = [
            ...ChatAvatar.brandPhotos(latestDeal),
            ...ChatAvatar.brandPhotos(campaign),
          ];
          return _buildChatRow(
            title: title == 'Campaign' ? 'Campaign #$id' : title,
            subtitle: [
              if (brand.isNotEmpty && brand != title) brand,
              if (preview != null) preview.text,
            ].join(' · '),
            photos: brandPhotos,
            avatarLabel: brand.isEmpty ? null : brand,
            photoLookup: _brandPhotoLookup(
              latestDeal?['brand_user_id'] ??
                  campaign['brand_user_id'] ??
                  campaign['user_id'],
              brand,
              brandPhotos,
            ),
            time: _messageTime(preview?.sentAt),
            unread: unread,
            onTap: () async {
              if (!await AuthApi.validateStoredSession() || !mounted) return;
              if (campaign['has_application'] != true) {
                await Get.to(() => CampaignDetailsScreen(campaign: campaign));
              } else {
                await Get.to(
                  () => ChatScreen3(
                    key: ValueKey('campaign-chat-$id'),
                    isCreator: true,
                    campaignId: id,
                    campaignName: title,
                    applicationStatus: status,
                  ),
                );
              }
              if (mounted) await _loadDeals();
            },
          );
        },
      ),
    );
  }

  Widget _buildCampaignList() {
    final campaigns = <int, List<Map<String, dynamic>>>{};
    for (final deal in _deals) {
      final id = _campaignId(deal);
      if (id != null) campaigns.putIfAbsent(id, () => []).add(deal);
    }
    final visibleCampaignIds = _visibleDeals.map(_campaignId).toSet();
    final entries = campaigns.entries
        .where((entry) => visibleCampaignIds.contains(entry.key))
        .toList();
    final titleCounts = <String, int>{};
    for (final entry in campaigns.entries) {
      final title = _campaignName(entry.value.first);
      titleCounts.update(
        title.toLowerCase(),
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    return RefreshIndicator(
      onRefresh: _loadDeals,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: entries.isEmpty ? 1 : entries.length,
        separatorBuilder: (_, _) =>
            const Divider(color: Color(0xFFE9DDFE), height: 1, thickness: 1),
        itemBuilder: (context, index) {
          if (entries.isEmpty) {
            return Padding(
              padding: const EdgeInsets.only(top: 110),
              child: Text(switch (_filter) {
                _ChatFilter.all => 'No campaigns with conversations yet.',
                _ChatFilter.active => 'No campaigns with active conversations.',
                _ChatFilter.unread =>
                  _deals.isNotEmpty &&
                          _deals.every((deal) => deal['unread_count'] == null)
                      ? 'Unread counts are unavailable.'
                      : 'No campaigns with unread conversations.',
                _ChatFilter.complete =>
                  'No campaigns with completed conversations.',
              }, textAlign: TextAlign.center),
            );
          }
          final entry = entries[index];
          final title = _campaignName(entry.value.first);
          final count = entry.value.length;
          final countLabel = count == 1
              ? '1 conversation'
              : '$count conversations';
          final campaignReference =
              entry.value.first['campaign_code'] ?? '#${entry.key}';
          final (messageDeal, preview) = _latestConversation(entry.value);
          final latestDeal = messageDeal ?? entry.value.first;
          final unread = _unreadTotal(entry.value);
          final subtitle = preview?.text ?? countLabel;
          final creatorPhotos = ChatAvatar.dealCreatorPhotos(
            latestDeal,
          ).toList();
          return _buildChatRow(
            title: title,
            subtitle: (titleCounts[title.toLowerCase()] ?? 0) > 1
                ? '$campaignReference · $subtitle'
                : subtitle,
            photos: creatorPhotos,
            photoLookup: _creatorPhotoLookup(latestDeal, creatorPhotos),
            avatarLabel: latestDeal['creator_name']?.toString(),
            time: _messageTime(preview?.sentAt),
            unread: unread,
            onTap: () async {
              await Get.to(
                () => ChatScreen3._brandCampaign(
                  switch (_filter) {
                    _ChatFilter.unread => _ChatFilter.unread,
                    _ChatFilter.complete => _ChatFilter.complete,
                    _
                        when entry.value.every(
                          (deal) =>
                              deal['deal_status']?.toString().toLowerCase() ==
                              'completed',
                        ) =>
                      _ChatFilter.complete,
                    _ => _ChatFilter.active,
                  },
                  key: ValueKey('campaign-chat-${entry.key}'),
                  campaignId: entry.key,
                  campaignName: title,
                ),
              );
              if (mounted) await _loadDeals();
            },
          );
        },
      ),
    );
  }

  Widget _buildDealItem(Map<String, dynamic> deal) {
    final id = int.tryParse((deal['deal_id'] ?? deal['id']).toString());
    final partner = (_isCreator ? deal['brand_name'] : deal['creator_name'])
        ?.toString()
        .trim();
    final campaign = deal['campaign_name']?.toString().trim();
    final name = partner == null || partner.isEmpty
        ? (_isCreator ? 'Brand' : 'Creator')
        : partner;
    final brandPhotos = [
      ...ChatAvatar.brandPhotos(deal),
      ...ChatAvatar.brandPhotos(_campaignPhotoData[_campaignId(deal)]),
    ];
    final creatorPhotos = _isCreator
        ? const <String?>[]
        : ChatAvatar.dealCreatorPhotos(deal).toList();
    final photoLookup = _isCreator
        ? _brandPhotoLookup(deal['brand_user_id'], partner, brandPhotos)
        : _creatorPhotoLookup(deal, creatorPhotos);
    final photos = _isCreator ? brandPhotos : creatorPhotos;
    final unread = int.tryParse(deal['unread_count']?.toString() ?? '') ?? 0;
    final preview = DealMessagePreview.fromDeal(deal);
    final time = _messageTime(preview.sentAt);
    final completed =
        deal['deal_status']?.toString().toLowerCase() == 'completed';
    final subtitle = [
      if (_isCreator) name,
      preview.text.isEmpty ? 'No messages yet' : preview.text,
    ].join(' · ');
    return _buildChatRow(
      title: _isCreator
          ? (campaign == null || campaign.isEmpty
                ? widget.campaignName ?? 'Campaign'
                : campaign)
          : (completed ? 'Campaign Complete' : name),
      subtitle: subtitle,
      photos: photos,
      photoLookup: photoLookup,
      time: time,
      unread: unread,
      avatarLabel: name,
      onTap: id == null
          ? null
          : () async {
              await Get.to(
                () => DealConversationScreen(
                  key: ValueKey('deal-$id'),
                  dealId: id,
                  expectedCampaignId: _campaignId(deal),
                  brandPhotos: brandPhotos,
                  isCreator: _isCreator,
                ),
              );
              if (mounted) await _loadDeals();
            },
    );
  }

  Widget _buildChatRow({
    required String title,
    required String subtitle,
    required Iterable<String?> photos,
    required String time,
    required int unread,
    required VoidCallback? onTap,
    Future<Map<String, dynamic>>? photoLookup,
    String? avatarLabel,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            if (photoLookup == null)
              ChatAvatar(label: avatarLabel ?? title, photos: photos)
            else
              FutureBuilder<Map<String, dynamic>>(
                key: ObjectKey(photoLookup),
                future: photoLookup,
                builder: (_, snapshot) => ChatAvatar(
                  label: avatarLabel ?? title,
                  photos: [
                    ...(_isCreator
                        ? ChatAvatar.brandProfilePhotos(snapshot.data)
                        : ChatAvatar.creatorPhotos(snapshot.data)),
                    ...photos,
                  ],
                ),
              ),
            SizedBox(width: _isBrandInbox ? 16 : 14),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1E1A34),
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              color: Color(0xFF666666),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (time.isNotEmpty || unread > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Column(
                        children: [
                          if (time.isNotEmpty)
                            Text(
                              time,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF757575),
                              ),
                            ),
                          if (time.isNotEmpty && unread > 0)
                            const SizedBox(height: 6),
                          if (unread > 0)
                            Semantics(
                              label: unread == 1
                                  ? '1 unread message'
                                  : '$unread unread messages',
                              excludeSemantics: true,
                              child: Container(
                                height: 18,
                                constraints: const BoxConstraints(minWidth: 18),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFB18CFF),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  unread > 99 ? '99+' : '$unread',
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    height: 1,
                                  ),
                                ),
                              ),
                            ),
                        ],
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

  (Map<String, dynamic>?, DealMessagePreview?) _latestConversation(
    Iterable<Map<String, dynamic>> deals,
  ) {
    Map<String, dynamic>? latestDeal;
    DealMessagePreview? latest;
    for (final deal in deals) {
      final preview = DealMessagePreview.fromDeal(deal);
      if (preview.text.isEmpty) continue;
      final date = preview.sentAt;
      final latestDate = latest?.sentAt;
      if (latest == null ||
          (date != null && (latestDate == null || date.isAfter(latestDate)))) {
        latestDeal = deal;
        latest = preview;
      }
    }
    return (latestDeal, latest);
  }

  int _unreadTotal(Iterable<Map<String, dynamic>> deals) => deals.fold(
    0,
    (total, deal) => total + (int.tryParse('${deal['unread_count']}') ?? 0),
  );

  String _messageTime(DateTime? value) {
    if (value == null) return '';
    final date = value.toLocal();
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    return '$hour:${date.minute.toString().padLeft(2, '0')} ${date.hour < 12 ? 'AM' : 'PM'}';
  }

  Widget _buildFilterChip(String label, _ChatFilter filter) {
    final isSelected = _filter == filter;
    return GestureDetector(
      onTap: () => setState(() => _filter = filter),
      behavior: HitTestBehavior.opaque,
      child: Container(
        alignment: Alignment.center,
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF8655FE) : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: isSelected
              ? null
              : Border.all(color: const Color(0xFFD6C8FF), width: 1.5),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: isSelected ? Colors.white : const Color(0xFF1E1A34),
          ),
        ),
      ),
    );
  }

  void _back() {
    if (Navigator.of(context).canPop()) {
      Get.back();
    } else {
      _openHome();
    }
  }

  void _openHome() => Get.offAll(
    () => _isCreator ? const CreatorHomeScreen() : const HomeScreen(),
  );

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
              onTap: _openHome,
              child: _buildNavIcon(
                'assets/images/home_icon.png',
                width: 20,
                height: 20,
              ),
            ),
            GestureDetector(
              onTap: () => Get.to(
                () => _isCreator
                    ? const ExploreScreen()
                    : const MyCampaignScreen(),
              ),
              child: _buildNavIcon(
                _isCreator
                    ? 'assets/images/explore_icon.png'
                    : 'assets/images/create_compaign_icon.png',
                width: _isCreator ? 22 : 26,
                height: 20,
              ),
            ),
            GestureDetector(
              onTap: () => Get.offAll(() => AiScreen(isCreator: _isCreator)),
              child: _buildNavIcon(
                'assets/images/ai_icon.png',
                width: 24,
                height: 20,
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _loadDeals,
              child: _buildNavIcon(
                'assets/images/message_icon.png',
                isActive: true,
                width: 21,
                height: 20,
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: RoleNavigation.openCurrentProfile,
              child: _buildNavIcon(
                'assets/images/person_icon.png',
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
    String icon, {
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
          Image.asset(
            icon,
            width: width,
            height: height,
            color: Colors.white,
            fit: BoxFit.contain,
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
