import 'package:flutter/material.dart';
import 'package:snaapii/widgets/app_back_icon.dart';

import '../../services/notification_api.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({
    super.key,
    required this.notifications,
    required this.loading,
    required this.error,
    required this.markingAll,
    required this.onRefresh,
    required this.onMarkAllRead,
    required this.onMarkRead,
  });

  final List<AppNotification> notifications;
  final bool loading;
  final String? error;
  final bool markingAll;
  final Future<void> Function() onRefresh;
  final VoidCallback onMarkAllRead;
  final ValueChanged<AppNotification> onMarkRead;

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final TextEditingController _searchController = TextEditingController();
  int _selectedFilterIndex = 0;

  final List<String> _filters = [
    'All',
    'Unread',
    'Campaign',
    'Payment',
    'Update',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _category(AppNotification item) {
    final type = item.type.trim().toLowerCase();
    switch (type) {
      case 'payment':
        return 'Payment';
      case 'campaign':
        return 'Campaign';
      case 'update':
        return 'Update';
    }
    final categoryText = '$type ${item.title.toLowerCase()}';
    if (RegExp(
      r'payment|payout|withdrawal|wallet|refund',
    ).hasMatch(categoryText)) {
      return 'Payment';
    }
    if (RegExp(r'campaign|application|collab').hasMatch(categoryText)) {
      return 'Campaign';
    }
    return 'Update';
  }

  bool _matchesFilter(AppNotification item, String filter) => switch (filter) {
    'All' => true,
    'Unread' => !item.isRead,
    _ => _category(item) == filter,
  };

  List<AppNotification> get _filteredNotifications {
    final query = _searchController.text.trim().toLowerCase();
    final filter = _filters[_selectedFilterIndex];
    return widget.notifications.where((item) {
      return _matchesFilter(item, filter) &&
          (query.isEmpty ||
              item.title.toLowerCase().contains(query) ||
              item.body.toLowerCase().contains(query));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filteredList = _filteredNotifications;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppBackIcon.purple,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const AppBackIcon(),
          onPressed: () => Navigator.of(context).pop(),
        ),
        centerTitle: true,
        title: const Text(
          'Notifications',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),

            // Search Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F5FA),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    color: Color(0xFF1E293B),
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Search...',
                    hintStyle: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13.5,
                      color: Color(0xFF94A3B8),
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: Color(0xFF64748B),
                      size: 22,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Filter Tabs
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: _filters.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final filter = _filters[index];
                  final isSelected = index == _selectedFilterIndex;
                  final count = widget.notifications
                      .where((item) => _matchesFilter(item, filter))
                      .length;

                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedFilterIndex = index;
                      });
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF384CF0)
                            : const Color(0xFFF3F5FA),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            filter,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: isSelected ? Colors.white : Colors.black,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF2639DB)
                                  : const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$count',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isSelected ? Colors.white : Colors.black,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),

            // Mark all as read
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Align(
                alignment: Alignment.centerRight,
                child: GestureDetector(
                  onTap:
                      widget.markingAll ||
                          widget.notifications.every((item) => item.isRead)
                      ? null
                      : widget.onMarkAllRead,
                  child: Text(
                    widget.markingAll ? 'Saving…' : 'Mark all as read',
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF384CF0),
                    ),
                  ),
                ),
              ),
            ),

            Expanded(
              child: widget.loading
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                      onRefresh: widget.onRefresh,
                      child: widget.error != null
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.all(24),
                              children: [
                                Text(
                                  widget.error!,
                                  textAlign: TextAlign.center,
                                ),
                                TextButton(
                                  onPressed: widget.onRefresh,
                                  child: const Text('Retry'),
                                ),
                              ],
                            )
                          : filteredList.isEmpty
                          ? _buildEmptyState()
                          : _buildNotificationList(filteredList),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // First image: Empty state
  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/no_notifications.png',
              width: 220,
              height: 220,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                // Fallback illustration
                return Container(
                  width: 180,
                  height: 180,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F5FA),
                    borderRadius: BorderRadius.circular(90),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.notifications_off_outlined,
                      size: 80,
                      color: Color(0xFF384CF0),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 22),
            Text(
              widget.notifications.isEmpty
                  ? 'No Notifications Yet'
                  : 'No Matching Notifications',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            if (widget.notifications.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  "You'll see all important updates here,\nlike campaigns, messages, payments\nand more.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                    color: Colors.black,
                    height: 1.45,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationList(List<AppNotification> list) {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final localizations = MaterialLocalizations.of(context);
    final grouped = <String, List<AppNotification>>{};
    for (final item in list) {
      final date = DateTime.tryParse(item.createdAt ?? '')?.toLocal();
      final day = date == null ? null : DateUtils.dateOnly(date);
      final section = day == today
          ? 'Today'
          : day == yesterday
          ? 'Yesterday'
          : day != null
          ? localizations.formatShortDate(day)
          : 'Earlier';
      grouped.putIfAbsent(section, () => []).add(item);
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      itemCount: grouped.length,
      itemBuilder: (context, index) {
        final sectionKey = grouped.keys.elementAt(index);
        final items = grouped[sectionKey]!;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 8),
              child: Text(
                sectionKey,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            ...items.map((item) => _buildNotificationCard(item)),
          ],
        );
      },
    );
  }

  Widget _buildNotificationCard(AppNotification item) {
    final (icon, iconColor, iconBackground) = switch (_category(item)) {
      'Campaign' => (
        Icons.campaign_outlined,
        const Color(0xFF384CF0),
        const Color(0xFFE9EDFF),
      ),
      'Payment' => (
        Icons.account_balance_wallet_outlined,
        const Color(0xFF15815B),
        const Color(0xFFE1F5EB),
      ),
      _ => (
        Icons.notifications_none_rounded,
        const Color(0xFF7653D8),
        const Color(0xFFF0EAFF),
      ),
    };
    final date = DateTime.tryParse(item.createdAt ?? '')?.toLocal();
    final time = date == null
        ? ''
        : MaterialLocalizations.of(context).formatTimeOfDay(
            TimeOfDay.fromDateTime(date),
            alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
          );
    return InkWell(
      onTap: item.isRead || item.id.isEmpty
          ? null
          : () => widget.onMarkRead(item),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Circular Icon Container
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconBackground,
                shape: BoxShape.circle,
              ),
              child: Center(child: Icon(icon, color: iconColor, size: 22)),
            ),
            const SizedBox(width: 12),

            // Title & Description
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF0F172A),
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.body,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: Color(0xFF64748B),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),

            // Time & Blue unread dot
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  time,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 6),
                if (!item.isRead)
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF384CF0),
                      shape: BoxShape.circle,
                    ),
                  )
                else
                  const SizedBox(height: 8),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
