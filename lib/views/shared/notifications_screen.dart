import 'package:flutter/material.dart';

import '../../services/auth_api.dart';
import '../../services/notification_api.dart';
import '../creator/notification_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _notifications = const [];
  bool _loading = true;
  bool _markingAll = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final notifications = await NotificationApi.list();
      if (!mounted) return;
      setState(() => _notifications = notifications);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markAllRead() async {
    if (_markingAll) return;
    setState(() => _markingAll = true);
    try {
      await NotificationApi.markAllRead();
      if (!mounted) return;
      setState(() {
        _notifications = _notifications.map((item) => item.asRead()).toList();
      });
    } on ApiException catch (error) {
      if (mounted) _message(error.message);
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  Future<void> _open(AppNotification item) async {
    if (item.isRead || item.id.isEmpty) return;
    try {
      await NotificationApi.markRead(item.id);
      if (!mounted) return;
      setState(() {
        _notifications = [
          for (final entry in _notifications)
            entry.id == item.id ? entry.asRead() : entry,
        ];
      });
    } on ApiException catch (error) {
      if (mounted) _message(error.message);
    }
  }

  void _message(String value) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(value)));

  @override
  Widget build(BuildContext context) => NotificationScreen(
    notifications: _notifications,
    loading: _loading,
    error: _error,
    markingAll: _markingAll,
    onRefresh: _load,
    onMarkAllRead: _markAllRead,
    onMarkRead: _open,
  );
}
