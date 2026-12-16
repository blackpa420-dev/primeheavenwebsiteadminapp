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
      _loading = true;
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

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) {
      return ErrorView(message: _error!, onRetry: _loadAll);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          title: 'Store details',
          subtitle: 'Name, tagline and support contact shown on the site.',
        ),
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
              const FieldLabel('Store name', required: true),
              AppTextField(controller: _storeNameCtrl, hint: 'Prime Heaven'),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Store tagline'),
              AppTextField(
                  controller: _storeTaglineCtrl,
                  hint: 'PARTNER OF YOUR SWEET MOMENTS'),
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
        const SizedBox(height: AppSpacing.s300),
        const SectionHeader(
          title: 'Tracking',
          subtitle: 'Analytics IDs and the shop sitemap.',
        ),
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
        const SizedBox(height: AppSpacing.s300),
        const SectionHeader(
          title: 'Notifications',
          subtitle: 'What the admin is notified about.',
        ),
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
        const SizedBox(height: AppSpacing.s300),
        const SectionHeader(
          title: 'Integrations',
          subtitle: 'Payment, courier and SMS providers.',
        ),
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
        const SizedBox(height: AppSpacing.s300),
        SectionHeader(
          title: 'Admin users',
          subtitle: 'People who can open this admin app.',
          trailing: FilledButton.icon(
            onPressed: _showAddUserDialog,
            icon: const Icon(PhosphorIconsFill.plus, size: 18),
            label: const Text('Add user'),
          ),
        ),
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
        const SizedBox(height: AppSpacing.s300),
        const SectionHeader(title: 'Danger zone'),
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
    );
  }
}
