// Prime Heaven Admin — shared widgets.
//
// The shell is the web Admin App's navy sidebar, rebuilt natively:
// 48px nav rows, 26px SOLID icons in 40px tiles, Manrope 800 headings,
// Newsreader 700 brand/page titles. On wide screens (>=900px) the panel
// is permanent; on phones it becomes a drawer. There is no login screen —
// the app opens straight into the console (Jabir's decision).

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../supabase_client.dart';
import '../theme.dart';

// ---------------------------------------------------------------------------
// Navigation model (15 sections in 6 groups — same as the web Admin App)
// ---------------------------------------------------------------------------

class NavItemDef {
  final String id;
  final String label;
  final IconData icon;
  const NavItemDef(this.id, this.label, this.icon);
}

class NavGroup {
  final String label;
  final List<NavItemDef> items;
  const NavGroup(this.label, this.items);
}

const List<NavGroup> navGroups = [
  NavGroup('Overview', [
    NavItemDef('dashboard', 'Dashboard', PhosphorIconsFill.squaresFour),
  ]),
  NavGroup('Shop', [
    NavItemDef('orders', 'Orders', PhosphorIconsFill.receipt),
    NavItemDef('products', 'Products', PhosphorIconsFill.package),
    NavItemDef('categories', 'Categories', PhosphorIconsFill.squaresFour),
    NavItemDef('customers', 'Customers', PhosphorIconsFill.users),
  ]),
  NavGroup('Money', [
    NavItemDef('payments', 'Payments', PhosphorIconsFill.wallet),
    NavItemDef('coupons', 'Coupons & Offers', PhosphorIconsFill.ticket),
    NavItemDef('expenses', 'Expenses & Returns', PhosphorIconsFill.chartLine),
  ]),
  NavGroup('Storefront', [
    NavItemDef('homepage', 'Homepage Content', PhosphorIconsFill.layout),
    NavItemDef('delivery', 'Delivery & Courier', PhosphorIconsFill.truck),
  ]),
  NavGroup('Inbox', [
    NavItemDef('reviews', 'Reviews & Q&A', PhosphorIconsFill.chatCircleDots),
    NavItemDef('chat', 'Live Chat', PhosphorIconsFill.chats),
    NavItemDef('notifications', 'Notifications', PhosphorIconsFill.bell),
    NavItemDef('engagement', 'Engagement', PhosphorIconsFill.megaphone),
  ]),
  NavGroup('Admin', [
    NavItemDef('settings', 'Settings', PhosphorIconsFill.gear),
  ]),
];

String navLabel(String id) {
  for (final g in navGroups) {
    for (final item in g.items) {
      if (item.id == id) return item.label;
    }
  }
  return id;
}

// ---------------------------------------------------------------------------
// Shell: permanent navy panel on wide screens, drawer on phones
// ---------------------------------------------------------------------------

class AdminScaffold extends StatelessWidget {
  final String current;
  final void Function(String id) onNavigate;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final String? title;

  const AdminScaffold({
    super.key,
    required this.current,
    required this.onNavigate,
    required this.body,
    this.actions,
    this.floatingActionButton,
    this.title,
  });

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 900;
    final panel = _NavPanel(current: current, onNavigate: onNavigate);
    final pageTitle = title ?? navLabel(current);
    if (wide) {
      return Scaffold(
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            panel,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TopBar(title: pageTitle, actions: actions),
                  Expanded(
                    child: SingleChildScrollView(
                      key: PageStorageKey('scroll-$current'),
                      padding: const EdgeInsets.all(AppSpacing.page),
                      child: body,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: floatingActionButton,
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(pageTitle,
            style: AppTextStyles.pageTitle.copyWith(fontSize: 20)),
        actions: actions,
      ),
      drawer: Drawer(child: panel),
      body: SingleChildScrollView(
        key: PageStorageKey('scroll-$current'),
        padding: const EdgeInsets.all(AppSpacing.page),
        child: body,
      ),
      floatingActionButton: floatingActionButton,
    );
  }
}

class _TopBar extends StatelessWidget {
  final String title;
  final List<Widget>? actions;
  const _TopBar({required this.title, this.actions});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.hairline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: AppTextStyles.pageTitle),
          ),
          if (actions != null) ...actions!,
        ],
      ),
    );
  }
}

class _NavPanel extends StatelessWidget {
  final String current;
  final void Function(String id) onNavigate;
  const _NavPanel({required this.current, required this.onNavigate});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280,
      color: AppColors.navyDeep,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Brand tile — Store logo in a violet tile, wordmark Manrope 800.
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius:
                          BorderRadius.circular(AppRadii.lg),
                    ),
                    child: ClipRRect(
                      borderRadius:
                          BorderRadius.circular(AppRadii.lg),
                      child: Image.asset(
                        'assets/images/store-logo.webp',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Prime Heaven',
                            style: AppTextStyles.brandWordmark
                                .copyWith(color: Colors.white)),
                        Text('PARTNER OF YOUR SWEET MOMENTS',
                            style: AppTextStyles.labelSmall
                                .copyWith(color: AppColors.navyLabel)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: ListView(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                children: [
                  for (final group in navGroups) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpacing.sm, AppSpacing.md, AppSpacing.sm, 4),
                      child: Text(
                        group.label.toUpperCase(),
                        style: AppTextStyles.labelSmall
                            .copyWith(color: AppColors.navyLabel),
                      ),
                    ),
                    for (final item in group.items)
                      _NavRow(
                        item: item,
                        selected: item.id == current,
                        onTap: () {
                          onNavigate(item.id);
                          if (Scaffold.of(context).hasDrawer) {
                            Navigator.of(context).pop();
                          }
                        },
                      ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                'Prime Heaven Admin · v1',
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.navyLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  final NavItemDef item;
  final bool selected;
  final VoidCallback onTap;
  const _NavRow({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.md),
        child: Container(
          height: AppSpacing.navRow,
          padding:
              const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          decoration: BoxDecoration(
            color: selected ? AppColors.navyRaised : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadii.md),
          ),
          child: Row(
            children: [
              // 40px tile, 26px SOLID icon — Jabir's bold rule.
              Container(
                width: AppSpacing.iconTile,
                height: AppSpacing.iconTile,
                alignment: Alignment.center,
                child: Icon(
                  item.icon,
                  size: AppSpacing.iconSize,
                  color: selected ? Colors.white : AppColors.navyLabel,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  item.label,
                  style: AppTextStyles.navLabel.copyWith(
                    color: selected ? Colors.white : AppColors.navyLabel,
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

// ---------------------------------------------------------------------------
// Cards, stats, states
// ---------------------------------------------------------------------------

class AdminCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const AdminCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.card),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.hairline),
      ),
      child: child,
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.sectionTitle),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: AppTextStyles.bodySmall),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String? delta;
  final IconData icon;
  final Color? iconColor;
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.delta,
    required this.icon,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTextStyles.label),
                const SizedBox(height: AppSpacing.xs),
                Text(value, style: AppTextStyles.statValue),
                if (delta != null) ...[
                  const SizedBox(height: 4),
                  Text(delta!, style: AppTextStyles.caption),
                ],
              ],
            ),
          ),
          Container(
            width: AppSpacing.iconTile,
            height: AppSpacing.iconTile,
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Icon(icon,
                size: AppSpacing.iconSize,
                color: iconColor ?? AppColors.accent),
          ),
        ],
      ),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 64),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorView({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(PhosphorIconsFill.warningCircle,
              size: 48, color: AppColors.bad),
          const SizedBox(height: AppSpacing.md),
          Text('Something went wrong',
              style: AppTextStyles.sectionTitle),
          const SizedBox(height: 4),
          Text(message,
              style: AppTextStyles.bodySmall,
              textAlign: TextAlign.center),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(PhosphorIconsBold.arrowClockwise, size: 18),
            label: const Text('Try again'),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.raised,
              borderRadius: BorderRadius.circular(AppRadii.lg),
            ),
            child: Icon(icon, size: 36, color: AppColors.faint),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(title, style: AppTextStyles.sectionTitle),
          const SizedBox(height: 4),
          Text(subtitle,
              style: AppTextStyles.bodySmall,
              textAlign: TextAlign.center),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.md),
            FilledButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Chips
// ---------------------------------------------------------------------------

Color statusColor(String status) {
  switch (status) {
    case 'pending':
      return AppColors.warn;
    case 'confirmed':
    case 'processing':
      return AppColors.accent;
    case 'shipped':
      return AppColors.navy;
    case 'delivered':
    case 'paid':
    case 'approved':
    case 'active':
      return AppColors.good;
    case 'cancelled':
    case 'returned':
    case 'rejected':
    case 'unpaid':
    case 'inactive':
      return AppColors.bad;
    default:
      return AppColors.secondary;
  }
}

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Text(
        status[0].toUpperCase() + status.substring(1),
        style: AppTextStyles.labelSmall.copyWith(color: color),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Forms
// ---------------------------------------------------------------------------

class FieldLabel extends StatelessWidget {
  final String text;
  final bool required;
  const FieldLabel(this.text, {super.key, this.required = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          text: text,
          style: AppTextStyles.label,
          children: required
              ? [
                  TextSpan(
                      text: ' *',
                      style: AppTextStyles.label
                          .copyWith(color: AppColors.bad)),
                ]
              : null,
        ),
      ),
    );
  }
}

class AppTextField extends StatelessWidget {
  final TextEditingController controller;
  final String? hint;
  final int maxLines;
  final TextInputType? keyboardType;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  const AppTextField({
    super.key,
    required this.controller,
    this.hint,
    this.maxLines = 1,
    this.keyboardType,
    this.enabled = true,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      enabled: enabled,
      onChanged: onChanged,
      decoration: InputDecoration(hintText: hint),
    );
  }
}

class SearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(PhosphorIconsBold.magnifyingGlass, size: 20),
        filled: true,
        fillColor: AppColors.surface,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Dialogs + feedback
// ---------------------------------------------------------------------------

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String body,
  String confirmLabel = 'Delete',
  bool destructive = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: AppTextStyles.sectionTitle),
      content: Text(body, style: AppTextStyles.body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: AppColors.bad,
                  foregroundColor: Colors.white,
                )
              : null,
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showSuccess(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: AppColors.good,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

void showError(BuildContext context, Object error) {
  final message =
      error is SupabaseException ? error.message : error.toString();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: AppColors.bad,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

// ---------------------------------------------------------------------------
// Small helpers
// ---------------------------------------------------------------------------

String paymentMethodLabel(String method) {
  switch (method) {
    case 'cod':
      return 'Cash on Delivery';
    case 'bkash':
      return 'bKash';
    case 'nagad':
      return 'Nagad';
    case 'rocket':
      return 'Rocket';
    case 'bank_transfer':
    case 'bank':
      return 'Bank Transfer';
    default:
      return method;
  }
}

// ---------------------------------------------------------------------------
// Thumbnails: an image source is either a bundled asset path
// (assets/...) or a remote URL (http...). Imported products and
// Supabase rows carry remote URLs — Image.asset cannot load those
// (it fails silently to the placeholder), so remote URLs go through
// Image.network instead. Empty source shows the fallback icon.
// ---------------------------------------------------------------------------

class AppThumb extends StatelessWidget {
  final String src;
  final double iconSize;
  final IconData fallbackIcon;
  final Color fallbackColor;
  const AppThumb({
    super.key,
    required this.src,
    this.iconSize = 28,
    this.fallbackIcon = PhosphorIconsFill.package,
    this.fallbackColor = AppColors.faint,
  });

  @override
  Widget build(BuildContext context) {
    final fallback =
        Icon(fallbackIcon, size: iconSize, color: fallbackColor);
    if (src.isEmpty) return fallback;
    if (src.startsWith('http')) {
      return Image.network(
        src,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      );
    }
    return Image.asset(
      src,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}
