// Prime Heaven Admin — Notifications.
//
// Alert toggles at the top (loaded from settings, saved immediately),
// then the notification list. Unread rows carry a violet left border
// and a bold title; tapping a row marks it read. No demo data: the
// database starts empty and the empty state says so. Returns only page
// content; main.dart wraps this screen in AdminScaffold.

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../models.dart';
import '../services/admin_api.dart';
import '../theme.dart';
import '../widgets/common.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<NotificationItem>? _items;
  String? _error;
  AppSettings? _settings;
  String? _savingKey;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _loadSettings();
  }

  Future<void> _loadNotifications() async {
    setState(() => _error = null);
    try {
      final items = await AdminApi.listNotifications();
      if (!mounted) return;
      setState(() => _items = items);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  Future<void> _loadSettings() async {
    try {
      final settings = await AdminApi.getSettings();
      if (!mounted) return;
      setState(() => _settings = settings);
    } catch (_) {
      // Fall back to the built-in defaults when settings cannot load.
      if (!mounted) return;
      setState(() => _settings = AppSettings({}));
    }
  }

  Future<void> _markAllRead() async {
    try {
      await AdminApi.markAllNotificationsRead();
      await _loadNotifications();
      if (mounted) showSuccess(context, 'All notifications marked as read.');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _openNotification(NotificationItem item) async {
    if (item.read) return;
    try {
      await AdminApi.markNotificationRead(item.id);
      await _loadNotifications();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _saveToggle(String key, bool value) async {
    final settings = _settings;
    if (settings == null || _savingKey != null) return;
    final previous = settings.getBool(key);
    setState(() {
      _savingKey = key;
      settings.values[key] = value.toString();
    });
    try {
      await AdminApi.saveSetting(key, value.toString());
    } catch (e) {
      if (!mounted) return;
      setState(() => settings.values[key] = previous.toString());
      showError(context, e);
    } finally {
      if (mounted) setState(() => _savingKey = null);
    }
  }

  IconData _iconFor(String kind) {
    switch (kind) {
      case 'order':
        return PhosphorIconsFill.receipt;
      case 'stock':
        return PhosphorIconsFill.package;
      case 'payment':
        return PhosphorIconsFill.wallet;
      case 'system':
      default:
        return PhosphorIconsFill.bell;
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items ?? const <NotificationItem>[];
    final hasUnread = items.any((n) => !n.read);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionHeader(
                title: 'Alert toggles',
                subtitle: 'Saved immediately when you switch one on or off.',
              ),
              _toggleRow(
                keyName: 'notify_new_order',
                title: 'New order alerts',
                subtitle: 'Notify when a new order arrives.',
              ),
              const Divider(height: 1),
              _toggleRow(
                keyName: 'notify_low_stock',
                title: 'Low stock alerts',
                subtitle: 'Notify when a product runs low on stock.',
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s300),
        SectionHeader(
          title: 'Notifications',
          subtitle: 'Newest first. Tap a row to mark it as read.',
          trailing: OutlinedButton.icon(
            onPressed: hasUnread ? _markAllRead : null,
            icon: const Icon(PhosphorIconsBold.checks, size: 18),
            label: const Text('Mark all read'),
          ),
        ),
        if (_items == null && _error == null)
          const LoadingView()
        else if (_error != null)
          ErrorView(message: _error!, onRetry: _loadNotifications)
        else if (items.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.bell,
            title: 'No notifications yet',
            subtitle: 'Order, stock and payment alerts will show here.',
          )
        else
          ...items.map(_notificationRow),
      ],
    );
  }

  Widget _toggleRow({
    required String keyName,
    required String title,
    required String subtitle,
  }) {
    final settings = _settings;
    final value = settings?.getBool(keyName) ?? false;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.cardTitle),
              const SizedBox(height: 2),
              Text(subtitle, style: AppText.bodySecondary),
            ],
          ),
        ),
        if (_savingKey == keyName)
          const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else
          Switch(
            value: value,
            activeColor: AppColors.accent,
            onChanged: settings == null
                ? null
                : (v) => _saveToggle(keyName, v),
          ),
      ],
    );
  }

  Widget _notificationRow(NotificationItem item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s100),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: item.read
              ? Border.all(color: AppColors.hairline)
              : const Border(
                  left: BorderSide(color: AppColors.accent, width: 3),
                  top: BorderSide(color: AppColors.hairline),
                  right: BorderSide(color: AppColors.hairline),
                  bottom: BorderSide(color: AppColors.hairline),
                ),
        ),
        child: InkWell(
          onTap: () => _openNotification(item),
          borderRadius: BorderRadius.circular(AppRadii.card),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s100),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: AppIcons.tile,
                  height: AppIcons.tile,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft,
                    borderRadius: BorderRadius.circular(AppRadii.tile),
                  ),
                  child: Icon(
                    _iconFor(item.kind),
                    size: AppIcons.size,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(width: AppSpacing.s100),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: item.read
                            ? AppText.cardTitle
                            : AppText.cardTitle.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                      ),
                      if (item.body.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(item.body, style: AppText.bodySecondary),
                      ],
                      const SizedBox(height: 2),
                      Text(timeAgo(item.createdAt), style: AppText.caption),
                    ],
                  ),
                ),
                if (!item.read)
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(top: 6, left: 8),
                    decoration: const BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
