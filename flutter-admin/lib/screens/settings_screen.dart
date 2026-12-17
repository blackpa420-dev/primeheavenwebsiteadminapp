// Prime Heaven Admin — Settings.
//
// Sections in one scroll, each with its own Save button: store details,
// tracking (Meta Pixel, GA4, sitemap generator), notifications,
// integrations (display only — all "Not connected yet"), admin users,
// and a danger zone that contains no destructive actions at all.
//
// Settings are loaded once with AdminApi.getSettings(); only keys the
// admin actually changed are written back with saveSetting.
//
// Key note: the store-contact keys used here are the canonical ones
// from AppSettings.defaults ('call_number', 'whatsapp_number',
// 'email', 'support_time') — the same keys the storefront reads, so
// edits here appear on the website.
//
// The screen returns page content only — main.dart wraps it in an
// AdminScaffold.

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../models.dart';
import '../services/admin_api.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _loading = true;
  String? _error;
  AppSettings? _settings;
  List<AdminUser> _users = [];
  bool _settingsApplied = false;
  final Set<int> _collapsed = {2, 3, 4, 5, 6};

  Widget _groupHeader(int n, String title, String subtitle) {
    final open = !_collapsed.contains(n);
    return InkWell(
      onTap: () => setState(() => open ? _collapsed.add(n) : _collapsed.remove(n)),
      child: Row(children: [
        Expanded(child: SectionHeader(title: title, subtitle: subtitle)),
        Icon(open ? PhosphorIconsFill.caretUp : PhosphorIconsFill.caretDown, size: 22, color: AppColors.accent),
      ]),
    );
  }

  final _storeNameCtrl = TextEditingController();
  final _storeTaglineCtrl = TextEditingController();
  final _supportPhoneCtrl = TextEditingController();
  final _supportWhatsappCtrl = TextEditingController();
  final _supportEmailCtrl = TextEditingController();
  final _supportHoursCtrl = TextEditingController();
  final _storeAddressCtrl = TextEditingController();
  final _metaPixelCtrl = TextEditingController();
  final _ga4Ctrl = TextEditingController();
  final _lowStockCtrl = TextEditingController();

  bool _notifyNewOrder = true;
  bool _notifyLowStock = true;
  bool _savingStore = false;
  Uint8List? _pickedLogoBytes;
  String? _pickedLogoName;
  String? _pickedLogoExt;
  String? _pickedLogoMime;
  int? _pickedLogoWidth;
  int? _pickedLogoHeight;
  bool _savingLogo = false;
  bool _removingLogo = false;
  bool _savingTracking = false;
  bool _savingLowStock = false;

  String? _sitemap;
  bool _sitemapLoading = false;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _storeTaglineCtrl.dispose();
    _supportPhoneCtrl.dispose();
    _supportWhatsappCtrl.dispose();
    _supportEmailCtrl.dispose();
    _supportHoursCtrl.dispose();
    _storeAddressCtrl.dispose();
    _metaPixelCtrl.dispose();
    _ga4Ctrl.dispose();
    _lowStockCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      if (!_settingsApplied) _loading = true;
      _error = null;
    });
    try {
      final settings = await AdminApi.getSettings();
      final users = await AdminApi.listAdminUsers();
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _users = users;
        _loading = false;
        if (!_settingsApplied) {
          _storeNameCtrl.text = settings.get('store_name');
          _storeTaglineCtrl.text = settings.get('store_tagline');
          _supportPhoneCtrl.text = settings.get('call_number');
          _supportWhatsappCtrl.text = settings.get('whatsapp_number');
          _supportEmailCtrl.text = settings.get('email');
          _supportHoursCtrl.text = settings.get('support_time');
          _storeAddressCtrl.text = settings.get('store_address');
          _metaPixelCtrl.text = settings.get('meta_pixel_id');
          _ga4Ctrl.text = settings.get('ga4_id');
          _lowStockCtrl.text =
              settings.get('low_stock_threshold');
          if (!_themeLoaded) _applySavedTheme(settings.get('theme_colors'));
          _notifyNewOrder = settings.getBool('notify_new_order');
          _notifyLowStock = settings.getBool('notify_low_stock');
          _settingsApplied = true;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _saveChanged(Map<String, TextEditingController> fields) async {
    final settings = _settings;
    if (settings == null) return;
    for (final entry in fields.entries) {
      final value = entry.value.text.trim();
      if (value != settings.get(entry.key)) {
        await AdminApi.saveSetting(entry.key, value);
      }
    }
    await _reloadSettings();
  }

  Future<void> _reloadSettings() async {
    final settings = await AdminApi.getSettings();
    if (!mounted) return;
    setState(() => _settings = settings);
  }


  // -------------------------------------------------------------------------
  // Store logo upload. Requirements shown on screen and enforced here:
  // PNG/JPG/WebP, transparent PNG/WebP recommended, full logo 1200x400
  // or square icon 512x512, minimum 512x170, maximum 4000x4000, 2 MB.
  // -------------------------------------------------------------------------

  Future<void> _pickFavicon() async {
    final files = await openFile(acceptedTypeGroups: [
      const XTypeGroup(label: 'Images', extensions: ['png', 'jpg', 'jpeg', 'webp'])
    ]);
    if (files == null) return;
    final bytes = await files.readAsBytes();
    if (bytes.length > 2 * 1024 * 1024) {
      if (mounted) showError(context, 'Favicon must be under 2 MB');
      return;
    }
    final ext = files.name.split('.').last.toLowerCase();
    if (!['png', 'jpg', 'jpeg', 'webp'].contains(ext)) {
      if (mounted) {
        showError(context,
            'Favicon PNG/JPG/WebP hote hobe (512x512 PNG best). .ico file cholbe na.');
      }
      return;
    }
    final mime = ext == 'png' ? 'image/png' : (ext == 'webp' ? 'image/webp' : 'image/jpeg');
    try {
      await AdminApi.uploadFavicon(bytes, ext == 'jpeg' ? 'jpg' : ext, mime);
      if (mounted) showSuccess(context, 'Favicon saved. Website tab icon updated.');
      await _loadAll();
    } catch (e) {
      if (mounted) showError(context, 'Favicon upload failed: $e');
    }
  }

  Future<void> _pickLogo() async {
    final picked = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(
          label: 'Logo image',
          extensions: <String>['png', 'jpg', 'jpeg', 'webp'],
        ),
      ],
    );
    if (picked == null) return;
    try {
      final bytes = await picked.readAsBytes();
      if (bytes.length > 2 * 1024 * 1024) {
        if (!mounted) return;
        showError(context, 'Logo file is over 2 MB. Pick a smaller file.');
        return;
      }
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final width = frame.image.width;
      final height = frame.image.height;
      frame.image.dispose();
      codec.dispose();
      if (width < 512 || height < 170) {
        if (!mounted) return;
        showError(context,
            'Logo is too small (${width}x$height). Minimum size is 512x170 px.');
        return;
      }
      if (width > 4000 || height > 4000) {
        if (!mounted) return;
        showError(context,
            'Logo is too large (${width}x$height). Maximum size is 4000x4000 px.');
        return;
      }
      final name = picked.name;
      final ext = name.contains('.')
          ? name.split('.').last.toLowerCase()
          : 'png';
      final mime = switch (ext) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'webp' => 'image/webp',
        _ => 'image/png',
      };
      if (!mounted) return;
      setState(() {
        _pickedLogoBytes = bytes;
        _pickedLogoName = name;
        _pickedLogoExt = ext == 'jpeg' ? 'jpg' : ext;
        _pickedLogoMime = mime;
        _pickedLogoWidth = width;
        _pickedLogoHeight = height;
      });
    } catch (_) {
      if (!mounted) return;
      showError(context, 'That file is not a readable PNG, JPG or WebP image.');
    }
  }

  Future<void> _saveLogo() async {
    final bytes = _pickedLogoBytes;
    final ext = _pickedLogoExt;
    final mime = _pickedLogoMime;
    if (bytes == null || ext == null || mime == null) return;
    setState(() => _savingLogo = true);
    try {
      final (_, oldDeleted) =
          await AdminApi.uploadStoreLogo(bytes, ext, mime);
      await _reloadSettings();
      if (!mounted) return;
      setState(() {
        _pickedLogoBytes = null;
        _pickedLogoName = null;
        _pickedLogoExt = null;
        _pickedLogoMime = null;
        _pickedLogoWidth = null;
        _pickedLogoHeight = null;
      });
      showSuccess(
        context,
        oldDeleted
            ? 'Store logo saved. Website updated, old logo deleted.'
            : 'Store logo saved and website updated, but the old logo file could not be deleted.',
      );
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _savingLogo = false);
    }
  }

  Future<void> _removeLogo() async {
    setState(() => _removingLogo = true);
    try {
      final deleted = await AdminApi.removeStoreLogo();
      await _reloadSettings();
      if (!mounted) return;
      showSuccess(
        context,
        deleted
            ? 'Store logo removed. Website is back to the built-in logo.'
            : 'Store logo removed from the website, but the file could not be deleted from storage.',
      );
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _removingLogo = false);
    }
  }

  Widget _logoPreview() {
    final picked = _pickedLogoBytes;
    final currentUrl = _settings?.get('store_logo_url') ?? '';
    Widget child;
    if (picked != null) {
      child = Image.memory(picked, fit: BoxFit.contain);
    } else if (currentUrl.isNotEmpty) {
      child = Image.network(
        currentUrl,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const Icon(
          PhosphorIconsFill.warningCircle,
          size: 32,
          color: AppColors.faint,
        ),
      );
    } else {
      child = Image.asset('assets/images/store-logo.webp',
          fit: BoxFit.contain);
    }
    return Container(
      height: 104,
      padding: const EdgeInsets.all(AppSpacing.s100),
      decoration: BoxDecoration(
        color: AppColors.raised,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Center(child: child),
    );
  }

  Future<void> _saveStoreDetails() async {
    setState(() => _savingStore = true);
    try {
      await _saveChanged({
        'store_name': _storeNameCtrl,
        'store_tagline': _storeTaglineCtrl,
        'call_number': _supportPhoneCtrl,
        'whatsapp_number': _supportWhatsappCtrl,
        'email': _supportEmailCtrl,
        'support_time': _supportHoursCtrl,
        'store_address': _storeAddressCtrl,
      });
      if (!mounted) return;
      showSuccess(context, 'Store details saved');
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _savingStore = false);
    }
  }

  Future<void> _saveTracking() async {
    setState(() => _savingTracking = true);
    try {
      await _saveChanged({
        'meta_pixel_id': _metaPixelCtrl,
        'ga4_id': _ga4Ctrl,
      });
      if (!mounted) return;
      showSuccess(context, 'Tracking saved');
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _savingTracking = false);
    }
  }

  Future<void> _saveLowStockThreshold() async {
    final value = int.tryParse(_lowStockCtrl.text.trim());
    if (value == null || value < 0) {
      showError(context, 'Low stock threshold must be a whole number.');
      return;
    }
    setState(() => _savingLowStock = true);
    try {
      await AdminApi.saveSetting('low_stock_threshold', value.toString());
      await _reloadSettings();
      if (!mounted) return;
      showSuccess(context, 'Low stock threshold saved');
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _savingLowStock = false);
    }
  }

  Future<void> _setNotify(String key, bool value) async {
    setState(() {
      if (key == 'notify_new_order') {
        _notifyNewOrder = value;
      } else {
        _notifyLowStock = value;
      }
    });
    try {
      await AdminApi.saveSetting(key, value.toString());
      await _reloadSettings();
      if (!mounted) return;
      showSuccess(context, 'Notification setting saved');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (key == 'notify_new_order') {
          _notifyNewOrder = !value;
        } else {
          _notifyLowStock = !value;
        }
      });
      showError(context, e);
    }
  }

  Future<void> _generateSitemap() async {
    setState(() {
      _sitemapLoading = true;
      _sitemap = null;
    });
    try {
      final products = await AdminApi.listProducts();
      final xml = AdminApi.buildSitemap(products);
      if (!mounted) return;
      setState(() => _sitemap = xml);
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _sitemapLoading = false);
    }
  }

  Future<void> _copySitemap() async {
    final xml = _sitemap;
    if (xml == null) return;
    await Clipboard.setData(ClipboardData(text: xml));
    if (!mounted) return;
    showSuccess(context, 'Sitemap copied');
  }

  Future<void> _showAddUserDialog() async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    var role = 'staff';
    var saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add admin user', style: AppText.sectionTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FieldLabel('Name', required: true),
                AppTextField(controller: nameCtrl, hint: 'Full name'),
                const SizedBox(height: AppSpacing.s200),
                const FieldLabel('Email', required: true),
                AppTextField(
                  controller: emailCtrl,
                  hint: 'name@example.com',
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: AppSpacing.s200),
                const FieldLabel('Role', required: true),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s100),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius:
                        BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: AppColors.hairline),
                  ),
                  child: DropdownButton<String>(
                    value: role,
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(
                          value: 'owner', child: Text('Owner')),
                      DropdownMenuItem(
                          value: 'staff', child: Text('Staff')),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setDialogState(() => role = v);
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (nameCtrl.text.trim().isEmpty ||
                          emailCtrl.text.trim().isEmpty) {
                        return;
                      }
                      setDialogState(() => saving = true);
                      try {
                        await AdminApi.saveAdminUser(AdminUser(
                          name: nameCtrl.text.trim(),
                          email: emailCtrl.text.trim(),
                          role: role,
                        ));
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } catch (e) {
                        setDialogState(() => saving = false);
                        if (ctx.mounted) showError(ctx, e);
                      }
                    },
              child: const Text('Add user'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    emailCtrl.dispose();
    if (saved == true) {
      if (!mounted) return;
      showSuccess(context, 'Admin user added');
      await _reloadUsers();
    }
  }

  Future<void> _reloadUsers() async {
    try {
      final users = await AdminApi.listAdminUsers();
      if (!mounted) return;
      setState(() => _users = users);
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Future<void> _deleteUser(AdminUser user) async {
    if (user.id == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Delete admin user?',
      body: '${user.name} (${user.email}) will lose admin access.',
    );
    if (!ok) return;
    try {
      await AdminApi.deleteAdminUser(user.id!);
      if (!mounted) return;
      showSuccess(context, 'Admin user deleted');
      await _reloadUsers();
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  String _roleLabel(String role) => role == 'owner' ? 'Owner' : 'Staff';

  Widget _iconTile(IconData icon) {
    return Container(
      width: AppIcons.tile,
      height: AppIcons.tile,
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(AppRadii.tile),
      ),
      child: Icon(icon, size: AppIcons.size, color: AppColors.accent),
    );
  }

  Widget _integrationCard({
    required IconData icon,
    required String name,
    required String note,
  }) {
    return AdminCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _iconTile(icon),
          const SizedBox(width: AppSpacing.s100),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: AppText.cardTitle),
                const SizedBox(height: AppSpacing.s50),
                const StatusChip('not connected'),
                const SizedBox(height: AppSpacing.s75),
                Text(note, style: AppText.bodySm),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _permissionRow(String role, List<bool> allowed) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s75),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(role, style: AppText.body),
          ),
          for (final ok in allowed)
            Expanded(
              child: Text(ok ? 'Yes' : 'No',
                  style: AppText.bodySm, textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }


  // -------------------------------------------------------------------------
  // Website colours. One settings row `theme_colors` (JSON) drives the
  // storefront: each word of the logo name, the tagline, Add to Cart and
  // Buy Now. Every part is solid or gradient, picked manually (swatches,
  // RGB sliders) or typed as hex. Auto match scans this app's own design
  // palette (brand violet, navy, gold, ink) and fills the fields; Cancel
  // auto restores exactly what was there before. Nothing reaches the
  // website until Save colours is tapped.
  // -------------------------------------------------------------------------

  static Map<String, Map<String, dynamic>> _defaultTheme() => {
        'prime': {'mode': 'solid', 'c1': '#1C1830', 'c2': '#000080', 'angle': 90},
        'heaven': {'mode': 'solid', 'c1': '#5D3FD3', 'c2': '#E9B949', 'angle': 90},
        'tagline': {'mode': 'solid', 'c1': '#7C7694', 'c2': '#5D3FD3', 'angle': 90},
        'add_cart': {'mode': 'solid', 'c1': '#5D3FD3', 'c2': '#000080', 'angle': 90},
        'buy_now': {'mode': 'solid', 'c1': '#000080', 'c2': '#5D3FD3', 'angle': 90},
        'category_outline': {'mode': 'solid', 'c1': '#5D3FD3', 'c2': '#000080', 'angle': 90},
        'search_bar': {'mode': 'solid', 'c1': '#5D3FD3', 'c2': '#000080', 'angle': 90},
        'timer_hours': {'mode': 'solid', 'c1': '#5D3FD3', 'c2': '#000080', 'angle': 90},
        'timer_minutes': {'mode': 'solid', 'c1': '#5D3FD3', 'c2': '#000080', 'angle': 90},
        'timer_seconds': {'mode': 'solid', 'c1': '#5D3FD3', 'c2': '#000080', 'angle': 90},
      };

  Map<String, Map<String, dynamic>> _theme = _defaultTheme();
  Map<String, Map<String, dynamic>>? _themeBeforeAuto;
  bool _autoApplied = false;
  bool _savingTheme = false;
  bool _themeLoaded = false;
  final _flashHoursCtrl = TextEditingController(text: '24');
  bool _savingFlash = false;

  Future<void> _startFlashSale() async {
    final hours = double.tryParse(_flashHoursCtrl.text.trim());
    if (hours == null || hours <= 0) {
      showError(context, 'Enter flash sale hours, like 24 or 48');
      return;
    }
    setState(() => _savingFlash = true);
    try {
      await AdminApi.saveSetting('flash_sale_hours', hours.toString());
      await AdminApi.saveSetting(
          'flash_sale_started_at', DateTime.now().toUtc().toIso8601String());
      if (!mounted) return;
      showSuccess(context, 'Flash sale timer started for $hours hours');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _savingFlash = false);
    }
  }

  static const _themeParts = <(String, String)>[
    ('prime', 'Logo name — Prime'),
    ('heaven', 'Logo name — Heaven'),
    ('tagline', 'Tagline'),
    ('add_cart', 'Add to Cart button'),
    ('buy_now', 'Buy Now button'),
    ('category_outline', 'Category outline'),
    ('search_bar', 'Search bar'),
    ('timer_hours', 'Flash timer — Hours card'),
    ('timer_minutes', 'Flash timer — Minutes card'),
    ('timer_seconds', 'Flash timer — Seconds card'),
  ];

  void _applySavedTheme(String raw) {
    final theme = _defaultTheme();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        for (final key in theme.keys) {
          final part = decoded[key];
          if (part is Map) {
            theme[key] = {
              'mode': part['mode'] == 'gradient' ? 'gradient' : 'solid',
              'c1': _validHex(part['c1']) ?? theme[key]!['c1'],
              'c2': _validHex(part['c2']) ?? theme[key]!['c2'],
              'angle': (part['angle'] is num)
                  ? (part['angle'] as num).toInt().clamp(0, 360)
                  : 90,
            };
          }
        }
      }
    } catch (_) {
      // Broken saved JSON: fall back to defaults, never crash Settings.
    }
    _theme = theme;
    _themeLoaded = true;
  }

  static String? _validHex(Object? value) {
    if (value is! String) return null;
    final v = value.trim().toUpperCase();
    return RegExp(r'^#[0-9A-F]{6}$').hasMatch(v) ? v : null;
  }

  static Color _hexColor(String hex) =>
      Color(int.parse('FF${hex.substring(1)}', radix: 16));

  static String _colorHex(Color c) {
    String two(int v) => v.toRadixString(16).padLeft(2, '0').toUpperCase();
    final value = c.toARGB32();
    return '#${two((value >> 16) & 0xFF)}${two((value >> 8) & 0xFF)}${two(value & 0xFF)}';
  }

  Map<String, Map<String, dynamic>> _copyTheme(
          Map<String, Map<String, dynamic>> source) =>
      {
        for (final e in source.entries)
          e.key: Map<String, dynamic>.from(e.value)
      };

  void _autoMatchTheme() {
    // Scan of this app's design palette: brand violet, navy, gold, ink.
    setState(() {
      _themeBeforeAuto = _copyTheme(_theme);
      _theme = {
        'prime': {'mode': 'gradient', 'c1': '#1C1830', 'c2': '#000080', 'angle': 90},
        'heaven': {'mode': 'gradient', 'c1': '#5D3FD3', 'c2': '#C9A24D', 'angle': 90},
        'tagline': {'mode': 'solid', 'c1': '#5D3FD3', 'c2': '#000080', 'angle': 90},
        'add_cart': {'mode': 'gradient', 'c1': '#5D3FD3', 'c2': '#000080', 'angle': 90},
        'buy_now': {'mode': 'gradient', 'c1': '#000080', 'c2': '#5D3FD3', 'angle': 90},
        'category_outline': {'mode': 'gradient', 'c1': '#5D3FD3', 'c2': '#C9A24D', 'angle': 90},
        'search_bar': {'mode': 'gradient', 'c1': '#5D3FD3', 'c2': '#000080', 'angle': 90},
        'timer_hours': {'mode': 'gradient', 'c1': '#5D3FD3', 'c2': '#000080', 'angle': 90},
        'timer_minutes': {'mode': 'gradient', 'c1': '#000080', 'c2': '#5D3FD3', 'angle': 90},
        'timer_seconds': {'mode': 'gradient', 'c1': '#C9A24D', 'c2': '#5D3FD3', 'angle': 90},
      };
      _autoApplied = true;
    });
  }

  void _cancelAutoTheme() {
    final before = _themeBeforeAuto;
    if (before == null) return;
    setState(() {
      _theme = _copyTheme(before);
      _themeBeforeAuto = null;
      _autoApplied = false;
    });
  }

  Future<void> _saveTheme() async {
    setState(() => _savingTheme = true);
    try {
      await AdminApi.saveSetting('theme_colors', jsonEncode(_theme));
      await _reloadSettings();
      if (!mounted) return;
      setState(() {
        _themeBeforeAuto = null;
        _autoApplied = false;
      });
      showSuccess(context, 'Website colours saved. Refresh the site to see them.');
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _savingTheme = false);
    }
  }

  Future<void> _pickColour(String partKey, String field) async {
    final current = _hexColor(_theme[partKey]![field] as String);
    var red = (current.toARGB32() >> 16) & 0xFF;
    var green = (current.toARGB32() >> 8) & 0xFF;
    var blue = current.toARGB32() & 0xFF;
    final hexCtrl =
        TextEditingController(text: _theme[partKey]![field] as String);
    const swatches = <String>[
      '#5D3FD3', '#000080', '#1C1830', '#C9A24D', '#E9B949', '#9A3B26',
      '#2F6B45', '#0E7490', '#BE185D', '#B45309', '#111827', '#FFFFFF',
      '#7C3AED', '#2563EB', '#059669', '#DC2626', '#EA580C', '#CA8A04',
      '#4A2FB8', '#17123A', '#7C7694', '#F8F7FB', '#000000', '#16A34A',
    ];
    final picked = await showDialog<Color>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final colour = Color.fromARGB(255, red, green, blue);
          void setFromHex(String raw) {
            final valid = _validHex(raw.startsWith('#') ? raw : '#$raw');
            if (valid == null) return;
            final c = _hexColor(valid);
            setDialogState(() {
              red = (c.toARGB32() >> 16) & 0xFF;
              green = (c.toARGB32() >> 8) & 0xFF;
              blue = c.toARGB32() & 0xFF;
            });
          }

          Widget slider(String label, int value, ValueChanged<int> onChanged) {
            return Row(
              children: [
                SizedBox(width: 18, child: Text(label, style: AppText.bodySm)),
                Expanded(
                  child: Slider(
                    value: value.toDouble(),
                    min: 0,
                    max: 255,
                    divisions: 255,
                    onChanged: (v) {
                      onChanged(v.round());
                      hexCtrl.text = _colorHex(
                          Color.fromARGB(255, red, green, blue));
                    },
                  ),
                ),
                SizedBox(
                    width: 36,
                    child: Text('$value',
                        style: AppText.bodySm, textAlign: TextAlign.right)),
              ],
            );
          }

          return AlertDialog(
            title: const Text('Choose colour'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: colour,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.hairline),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _colorHex(colour),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: colour.computeLuminance() > 0.5
                            ? Colors.black
                            : Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final hex in swatches)
                        InkWell(
                          onTap: () {
                            setFromHex(hex);
                            hexCtrl.text = hex;
                          },
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: _hexColor(hex),
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.hairline),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  slider('R', red,
                      (v) => setDialogState(() => red = v)),
                  slider('G', green,
                      (v) => setDialogState(() => green = v)),
                  slider('B', blue,
                      (v) => setDialogState(() => blue = v)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: hexCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Hex code',
                      hintText: '#5D3FD3',
                    ),
                    onChanged: setFromHex,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(colour),
                child: const Text('Use colour'),
              ),
            ],
          );
        },
      ),
    );
    hexCtrl.dispose();
    if (picked == null || !mounted) return;
    setState(() => _theme[partKey]![field] = _colorHex(picked));
  }

  LinearGradient _partGradient(Map<String, dynamic> part) {
    final angle = (part['angle'] as int) * math.pi / 180;
    final dx = math.cos(angle);
    final dy = math.sin(angle);
    return LinearGradient(
      begin: Alignment(-dx, -dy),
      end: Alignment(dx, dy),
      colors: [
        _hexColor(part['c1'] as String),
        _hexColor(part['c2'] as String),
      ],
    );
  }

  Widget _previewWord(String text, Map<String, dynamic> part,
      {double size = 26}) {
    final style = TextStyle(fontSize: size, fontWeight: FontWeight.w800);
    if (part['mode'] == 'gradient') {
      return ShaderMask(
        shaderCallback: (bounds) => _partGradient(part).createShader(bounds),
        blendMode: BlendMode.srcIn,
        child: Text(text, style: style.copyWith(color: Colors.white)),
      );
    }
    return Text(text,
        style: style.copyWith(color: _hexColor(part['c1'] as String)));
  }

  Widget _previewButton(String label, Map<String, dynamic> part) {
    return Container(
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: part['mode'] == 'gradient' ? _partGradient(part) : null,
        color: part['mode'] == 'gradient'
            ? null
            : _hexColor(part['c1'] as String),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(label,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w700)),
    );
  }

  Widget _colourChip(String partKey, String field, String label) {
    final hex = _theme[partKey]![field] as String;
    return InkWell(
      onTap: () => _pickColour(partKey, field),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.hairline),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: _hexColor(hex),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.hairline),
              ),
            ),
            const SizedBox(width: 8),
            Text('$label $hex', style: AppText.bodySm),
          ],
        ),
      ),
    );
  }

  Widget _themePartEditor(String partKey, String title) {
    final part = _theme[partKey]!;
    final gradient = part['mode'] == 'gradient';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(title),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              label: Text('Solid',
                  style: TextStyle(
                      color: !gradient ? Colors.white : null,
                      fontWeight: FontWeight.w700)),
              selectedColor: AppColors.accent,
              checkmarkColor: Colors.white,
              selected: !gradient,
              onSelected: (_) =>
                  setState(() => _theme[partKey]!['mode'] = 'solid'),
            ),
            ChoiceChip(
              label: Text('Gradient',
                  style: TextStyle(
                      color: gradient ? Colors.white : null,
                      fontWeight: FontWeight.w700)),
              selectedColor: AppColors.accent,
              checkmarkColor: Colors.white,
              selected: gradient,
              onSelected: (_) =>
                  setState(() => _theme[partKey]!['mode'] = 'gradient'),
            ),
            _colourChip(partKey, 'c1', gradient ? 'From' : 'Colour'),
            if (gradient) _colourChip(partKey, 'c2', 'To'),
          ],
        ),
        if (gradient)
          Row(
            children: [
              const SizedBox(
                  width: 64, child: Text('Angle', style: AppText.bodySm)),
              Expanded(
                child: Slider(
                  value: (part['angle'] as int).toDouble(),
                  min: 0,
                  max: 360,
                  divisions: 72,
                  onChanged: (v) => setState(
                      () => _theme[partKey]!['angle'] = v.round()),
                ),
              ),
              SizedBox(
                width: 48,
                child: Text('${part['angle']}°',
                    style: AppText.bodySm, textAlign: TextAlign.right),
              ),
            ],
          ),
      ],
    );
  }

  Widget _themeColoursCard() {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Tap a colour to pick manually with swatches and sliders, or type a hex code. '
            'Auto match scans the app design palette and fills every part; Cancel auto brings the previous colours back. '
            'Nothing changes on the website until you tap Save colours.',
            style: AppText.bodySm,
          ),
          const SizedBox(height: AppSpacing.s200),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.hairline),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _previewWord('Prime ', _theme['prime']!),
                    _previewWord('Heaven', _theme['heaven']!),
                  ],
                ),
                const SizedBox(height: 4),
                if ((_storeTaglineCtrl.text).trim().isNotEmpty)
                  _previewWord(_storeTaglineCtrl.text.trim(),
                      _theme['tagline']!,
                      size: 11),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                        child: _previewButton(
                            'Add to Cart', _theme['add_cart']!)),
                    const SizedBox(width: 10),
                    Expanded(
                        child:
                            _previewButton('Buy Now', _theme['buy_now']!)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.s200),
          Wrap(
            spacing: AppSpacing.s100,
            runSpacing: AppSpacing.s75,
            children: [
              FilledButton.icon(
                onPressed: _autoMatchTheme,
                icon: const Icon(PhosphorIconsFill.magicWand, size: 18),
                label: const Text('Auto match'),
              ),
              if (_autoApplied)
                OutlinedButton.icon(
                  onPressed: _cancelAutoTheme,
                  icon: const Icon(PhosphorIconsFill.arrowCounterClockwise,
                      size: 18),
                  label: const Text('Cancel auto'),
                ),
              OutlinedButton(
                onPressed: () => setState(() {
                  _theme = _defaultTheme();
                  _themeBeforeAuto = null;
                  _autoApplied = false;
                }),
                child: const Text('Reset default'),
              ),
            ],
          ),
          for (final (key, title) in _themeParts) ...[
            const SizedBox(height: AppSpacing.s200),
            _themePartEditor(key, title),
          ],
          const SizedBox(height: AppSpacing.s200),
          const FieldLabel('Flash sale timer (hours)'),
          Row(
            children: [
              SizedBox(
                width: 140,
                child: AppTextField(
                    controller: _flashHoursCtrl, hint: '24'),
              ),
              const SizedBox(width: AppSpacing.md),
              FilledButton(
                onPressed: _savingFlash ? null : _startFlashSale,
                child: Text(_savingFlash ? 'Starting…' : 'Start timer now'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s200),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _savingTheme ? null : _saveTheme,
              child: Text(_savingTheme ? 'Saving…' : 'Save colours'),
            ),
          ),
        ],
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) {
      return ErrorView(message: _error!, onRetry: _loadAll);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text('Settings groups', style: AppText.cardTitle),
              SizedBox(height: AppSpacing.s50),
              Text(
                '1. Store & logo — name, slogan, logo, contact\n'
                '2. Website design — colours, category outline, search bar, timer cards, flash sale timer\n'
                '3. Tracking & SEO — Meta Pixel, GA4, sitemap\n'
                '4. Notifications & stock — order/low-stock alerts\n'
                '5. Integrations — payment, courier, SMS\n'
                '6. Admin users & danger zone',
                style: AppText.bodySecondary,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s300),
        _groupHeader(1, '1. Store & logo', 'Store name, slogan, logo and support contact on the website.'),
        if (!_collapsed.contains(1)) ...[
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FieldLabel('Store logo'),
              _logoPreview(),
              const SizedBox(height: AppSpacing.s75),
              const Text(
                'Image requirements: PNG, JPG or WebP. Transparent PNG/WebP is best. '
                'Full logo: 1200x400 px. Square icon: 512x512 px. '
                'Minimum 512x170 px, maximum 4000x4000 px, file size maximum 2 MB. '
                'Saving a new logo updates the website and deletes the old logo from Supabase storage automatically.',
                style: AppText.bodySm,
              ),
              if (_pickedLogoName != null) ...[
                const SizedBox(height: AppSpacing.s75),
                Text(
                  'Selected: $_pickedLogoName (${_pickedLogoWidth}x${_pickedLogoHeight} px)',
                  style: AppText.bodySm,
                ),
              ],
              const SizedBox(height: AppSpacing.s100),
              Wrap(
                spacing: AppSpacing.s100,
                runSpacing: AppSpacing.s75,
                children: [
                  OutlinedButton.icon(
                    onPressed: _savingLogo ? null : _pickLogo,
                    icon: const Icon(PhosphorIconsFill.image, size: 18),
                    label: const Text('Choose logo'),
                  ),
                  FilledButton.icon(
                    onPressed:
                        (_pickedLogoBytes == null || _savingLogo)
                            ? null
                            : _saveLogo,
                    icon: const Icon(PhosphorIconsFill.checkCircle, size: 18),
                    label: Text(_savingLogo ? 'Saving…' : 'Save logo'),
                  ),
                  if ((_settings?.get('store_logo_url') ?? '').isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: _removingLogo ? null : _removeLogo,
                      icon: const Icon(PhosphorIconsFill.trash, size: 18),
                      label:
                          Text(_removingLogo ? 'Removing…' : 'Remove logo'),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Favicon (browser tab icon)'),
              if ((_settings?.get('favicon_url') ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Image.network(_settings!.get('favicon_url'),
                      width: 48, height: 48),
                ),
              const Text(
                'Size guide: square PNG 512x512 px best (minimum 192x192, maximum 1024x1024), transparent background, maximum 2 MB. Upload korlei website-er favicon hisebe use hobe.',
                style: AppText.bodySm,
              ),
              const SizedBox(height: AppSpacing.s100),
              OutlinedButton.icon(
                onPressed: _pickFavicon,
                icon: const Icon(PhosphorIconsFill.image, size: 18),
                label: const Text('Upload favicon'),
              ),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Store name', required: true),
              AppTextField(controller: _storeNameCtrl, hint: 'Prime Heaven'),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Slogan (leave empty to hide it)'),
              AppTextField(
                  controller: _storeTaglineCtrl,
                  hint: 'Leave empty to hide the slogan'),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Support phone'),
              AppTextField(
                controller: _supportPhoneCtrl,
                hint: '+8809658959694',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Support WhatsApp'),
              AppTextField(
                controller: _supportWhatsappCtrl,
                hint: '+8801331170211',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Support email'),
              AppTextField(
                controller: _supportEmailCtrl,
                hint: 'primeheavencollections@gmail.com',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Support hours'),
              AppTextField(controller: _supportHoursCtrl, hint: '10am–8pm'),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Store address'),
              AppTextField(
                  controller: _storeAddressCtrl,
                  hint: 'Mymensingh, Bangladesh',
                  maxLines: 2),
              const SizedBox(height: AppSpacing.s200),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _savingStore ? null : _saveStoreDetails,
                  child: Text(_savingStore ? 'Saving…' : 'Save store details'),
                ),
              ),
            ],
          ),
        ),
        ],
        const SizedBox(height: AppSpacing.s300),
        _groupHeader(2, '2. Website design colours & flash timer', 'Logo words, buttons, category outline, search bar, timer cards and flash sale duration.'),
        if (!_collapsed.contains(2)) ...[
        _themeColoursCard(),
        ],
        const SizedBox(height: AppSpacing.s300),
        _groupHeader(3, '3. Tracking & SEO', 'Meta Pixel, GA4 and sitemap for ads and Google.'),
        if (!_collapsed.contains(3)) ...[
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FieldLabel('Meta Pixel ID'),
              AppTextField(controller: _metaPixelCtrl, hint: 'Pixel ID'),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('GA4 measurement ID'),
              AppTextField(controller: _ga4Ctrl, hint: 'G-XXXXXXXXXX'),
              const SizedBox(height: AppSpacing.s200),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _savingTracking ? null : _saveTracking,
                  child: Text(
                      _savingTracking ? 'Saving…' : 'Save tracking'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s100),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Sitemap', style: AppText.cardTitle),
              const SizedBox(height: AppSpacing.s50),
              const Text(
                'Builds an XML sitemap from the live product catalog: the homepage plus /product/<slug> for every active product.',
                style: AppText.bodySecondary,
              ),
              const SizedBox(height: AppSpacing.s200),
              Row(
                children: [
                  FilledButton.icon(
                    onPressed: _sitemapLoading ? null : _generateSitemap,
                    icon: const Icon(PhosphorIconsFill.treeStructure, size: 18),
                    label: Text(_sitemapLoading
                        ? 'Generating…'
                        : 'Generate sitemap'),
                  ),
                  const SizedBox(width: AppSpacing.s100),
                  if (_sitemap != null)
                    OutlinedButton.icon(
                      onPressed: _copySitemap,
                      icon: const Icon(PhosphorIconsFill.copy, size: 18),
                      label: const Text('Copy'),
                    ),
                ],
              ),
              if (_sitemap != null) ...[
                const SizedBox(height: AppSpacing.s200),
                Container(
                  height: 240,
                  padding: const EdgeInsets.all(AppSpacing.s100),
                  decoration: BoxDecoration(
                    color: AppColors.raised,
                    borderRadius:
                        BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: AppColors.hairline),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(_sitemap!, style: AppText.bodySm),
                  ),
                ),
              ],
            ],
          ),
        ),
        ],
        const SizedBox(height: AppSpacing.s300),
        _groupHeader(4, '4. Notifications & stock alert', 'New order and low stock notifications.'),
        if (!_collapsed.contains(4)) ...[
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Notify on new order',
                        style: AppText.cardTitle),
                  ),
                  Switch(
                    value: _notifyNewOrder,
                    activeColor: AppColors.accent,
                    onChanged: (v) =>
                        _setNotify('notify_new_order', v),
                  ),
                ],
              ),
              const Divider(),
              Row(
                children: [
                  const Expanded(
                    child: Text('Notify on low stock',
                        style: AppText.cardTitle),
                  ),
                  Switch(
                    value: _notifyLowStock,
                    activeColor: AppColors.accent,
                    onChanged: (v) =>
                        _setNotify('notify_low_stock', v),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Low stock threshold'),
              AppTextField(
                controller: _lowStockCtrl,
                hint: '5',
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: AppSpacing.s200),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed:
                      _savingLowStock ? null : _saveLowStockThreshold,
                  child: Text(_savingLowStock
                      ? 'Saving…'
                      : 'Save threshold'),
                ),
              ),
            ],
          ),
        ),
        ],
        const SizedBox(height: AppSpacing.s300),
        _groupHeader(5, '5. Integrations', 'Payment gateway, courier and SMS providers.'),
        if (!_collapsed.contains(5)) ...[
        _integrationCard(
          icon: PhosphorIconsFill.wallet,
          name: 'bKash Payment Gateway',
          note: 'Not connected yet. Payments are verified manually by TrxID on the Payments screen.',
        ),
        const SizedBox(height: AppSpacing.s100),
        _integrationCard(
          icon: PhosphorIconsFill.wallet,
          name: 'ZiniPay',
          note: 'Not connected yet.',
        ),
        const SizedBox(height: AppSpacing.s100),
        _integrationCard(
          icon: PhosphorIconsFill.truck,
          name: 'Pathao',
          note: 'Not connected yet. Courier tracking is manual per order.',
        ),
        const SizedBox(height: AppSpacing.s100),
        _integrationCard(
          icon: PhosphorIconsFill.truck,
          name: 'Steadfast',
          note: 'Not connected yet. Courier tracking is manual per order.',
        ),
        const SizedBox(height: AppSpacing.s100),
        _integrationCard(
          icon: PhosphorIconsFill.chatCircleDots,
          name: 'SMS provider',
          note: 'Not connected yet. No SMS is sent from this app.',
        ),
        ],
        const SizedBox(height: AppSpacing.s300),
        _groupHeader(6, 'Admin users', 'People who can open this admin app.'),
        if (!_collapsed.contains(6)) ...[
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _showAddUserDialog,
            icon: const Icon(PhosphorIconsFill.plus, size: 18),
            label: const Text('Add user'),
          ),
        ),
        const SizedBox(height: AppSpacing.s100),
        if (_users.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.users,
            title: 'No admin users yet',
            subtitle: 'Add the first admin user.',
          )
        else
          for (final user in _users) ...[
            AdminCard(
              child: Row(
                children: [
                  _iconTile(PhosphorIconsFill.user),
                  const SizedBox(width: AppSpacing.s100),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.name, style: AppText.cardTitle),
                        Text(user.email, style: AppText.bodySecondary),
                      ],
                    ),
                  ),
                  StatusChip(_roleLabel(user.role).toLowerCase()),
                  IconButton(
                    onPressed: () => _deleteUser(user),
                    icon: const Icon(PhosphorIconsFill.trash,
                        size: AppIcons.size, color: AppColors.bad),
                    tooltip: 'Delete admin user',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s100),
          ],
        const SizedBox(height: AppSpacing.s200),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Roles — display only', style: AppText.cardTitle),
              const SizedBox(height: AppSpacing.s50),
              const Text(
                'This table only shows what each role is meant to do. Roles are not enforced by the app.',
                style: AppText.bodySecondary,
              ),
              const SizedBox(height: AppSpacing.s100),
              const Row(
                children: [
                  Expanded(flex: 2, child: SizedBox.shrink()),
                  Expanded(
                      child: Text('Orders',
                          style: AppText.bodySm,
                          textAlign: TextAlign.center)),
                  Expanded(
                      child: Text('Products',
                          style: AppText.bodySm,
                          textAlign: TextAlign.center)),
                  Expanded(
                      child: Text('Settings',
                          style: AppText.bodySm,
                          textAlign: TextAlign.center)),
                  Expanded(
                      child: Text('Users',
                          style: AppText.bodySm,
                          textAlign: TextAlign.center)),
                ],
              ),
              const Divider(),
              _permissionRow('Owner', const [true, true, true, true]),
              const Divider(),
              _permissionRow('Staff', const [true, true, false, false]),
            ],
          ),
        ),
        ],
        const SizedBox(height: AppSpacing.s300),
        _groupHeader(7, '6. Danger zone', 'Careful — these actions cannot be undone.'),
        if (!_collapsed.contains(7)) ...[
        Container(
          padding: const EdgeInsets.all(AppSpacing.card),
          decoration: BoxDecoration(
            color: AppColors.badSoft,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: AppColors.hairline),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _iconTile(PhosphorIconsFill.warning),
              const SizedBox(width: AppSpacing.s100),
              const Expanded(
                child: Text(
                  'The database is shared with the live website, so changes here affect primeheaven.site immediately. There are no destructive actions on this screen.',
                  style: AppText.body,
                ),
              ),
            ],
          ),
        ),
        ],
      ],
    );
  }
}
