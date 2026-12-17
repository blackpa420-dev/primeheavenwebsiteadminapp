// Prime Heaven Admin — Categories.
//
// Grid of category cards with product counts. Show/hide toggle saves
// immediately (same as the web admin). Add / edit / delete. The web
// admin's 11 demo categories are NOT seeded — the live database starts
// empty and Jabir adds his own.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../models.dart';
import '../services/admin_api.dart';
import '../supabase_client.dart';
import '../theme.dart';
import '../widgets/common.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  List<Category> _categories = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final categories = await AdminApi.listCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is SupabaseException ? e.message : e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _toggleVisible(Category category, bool visible) async {
    try {
      await AdminApi.setCategoryVisible(category.id, visible);
      setState(() => category.visible = visible);
      if (!mounted) return;
      showSuccess(context,
          visible ? 'Category shown on the shop' : 'Category hidden');
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Future<void> _openForm({Category? category}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (ctx) =>
            _CategoryFormPage(category: category, all: _categories),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _delete(Category category) async {
    if (category.productCount > 0) {
      showError(context,
          'This category still has ${category.productCount} products. Move or delete them first.');
      return;
    }
    final ok = await confirmDialog(
      context,
      title: 'Delete category?',
      body: '"${category.nameEn}" will be removed. This cannot be undone.',
    );
    if (!ok) return;
    try {
      await AdminApi.deleteCategory(category.id);
      if (!mounted) return;
      showSuccess(context, 'Category deleted');
      _load();
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final columns = width > 1100 ? 4 : (width > 700 ? 3 : 2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Categories on the shop are shown or hidden from here.',
                style: AppTextStyles.bodySmall,
              ),
            ),
            FilledButton.icon(
              onPressed: () => _openForm(),
              icon: const Icon(PhosphorIconsBold.plus, size: 18),
              label: const Text('Add category'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (_loading)
          const LoadingView()
        else if (_error != null)
          ErrorView(message: _error!, onRetry: _load)
        else if (_categories.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.squaresFour,
            title: 'No categories yet',
            subtitle:
                'Add your first category — products are grouped by category on the shop.',
          )
        else
          Column(
            children: [
              for (final c in _categories)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: _CategoryCard(
                    category: c,
                    parentName: c.parentId == null
                        ? null
                        : _categories
                            .where((x) => x.id == c.parentId)
                            .map((x) => x.nameEn)
                            .firstOrNull,
                    onToggle: (v) => _toggleVisible(c, v),
                    onEdit: () => _openForm(category: c),
                    onDelete: () => _delete(c),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final Category category;
  final String? parentName;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _CategoryCard({
    required this.category,
    required this.parentName,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius:
                  BorderRadius.circular(category.imageRadius * 0.64),
            ),
            clipBehavior: Clip.antiAlias,
            child: AppThumb(
              src: category.image,
              iconSize: 26,
              fallbackIcon: PhosphorIconsFill.squaresFour,
              fallbackColor: AppColors.accent,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(category.nameEn,
                    style: AppTextStyles.bodyBold,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                if (category.nameBn.isNotEmpty)
                  Text(category.nameBn,
                      style: AppTextStyles.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                Text(
                  parentName == null
                      ? 'Main category · ${category.productCount} products'
                      : 'Sub of $parentName · ${category.productCount} products',
                  style: AppTextStyles.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(category.visible ? 'Shown on shop' : 'Hidden',
                    style: AppTextStyles.label),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Switch(value: category.visible, onChanged: onToggle),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: onEdit,
                    icon: const Icon(PhosphorIconsBold.pencilSimple, size: 20),
                    tooltip: 'Edit',
                  ),
                  IconButton(
                    onPressed: onDelete,
                    icon: const Icon(PhosphorIconsBold.trash,
                        size: 20, color: AppColors.bad),
                    tooltip: 'Delete',
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryFormPage extends StatefulWidget {
  final Category? category;
  final List<Category> all;
  const _CategoryFormPage({required this.category, required this.all});

  @override
  State<_CategoryFormPage> createState() => _CategoryFormPageState();
}

class _CategoryFormPageState extends State<_CategoryFormPage> {
  late final TextEditingController _nameEn;
  late final TextEditingController _nameBn;
  late final TextEditingController _slug;
  late final TextEditingController _image;
  late bool _visible;
  int? _parentId;
  double _radius = 50;
  Uint8List? _pickedBytes;
  Offset _cropOffset = Offset.zero;
  double _cropZoom = 1;
  ui.Image? _cropImage;
  String? _pickedExt;
  String? _pickedMime;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.category;
    _nameEn = TextEditingController(text: c?.nameEn ?? '');
    _nameBn = TextEditingController(text: c?.nameBn ?? '');
    _slug = TextEditingController(text: c?.slug ?? '');
    _image = TextEditingController(text: c?.image ?? '');
    _visible = c?.visible ?? true;
    _parentId = c?.parentId;
    _radius = (c?.imageRadius ?? 50).toDouble();
  }

  Future<void> _pickImage() async {
    final picked = await openFile(acceptedTypeGroups: const <XTypeGroup>[
      XTypeGroup(
          label: 'Category image',
          extensions: <String>['png', 'jpg', 'jpeg', 'webp']),
    ]);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (bytes.length > 2 * 1024 * 1024) {
      if (mounted) showError(context, 'Image must be 2 MB or smaller');
      return;
    }
    final ext = picked.name.split('.').last.toLowerCase();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    setState(() {
      _cropImage = frame.image;
      _cropOffset = Offset.zero;
      _cropZoom = 1;
      _pickedBytes = bytes;
      _pickedExt = ext == 'jpeg' ? 'jpg' : ext;
      _pickedMime = ext == 'png'
          ? 'image/png'
          : (ext == 'webp' ? 'image/webp' : 'image/jpeg');
    });
  }

  @override
  void dispose() {
    _nameEn.dispose();
    _nameBn.dispose();
    _slug.dispose();
    _image.dispose();
    super.dispose();
  }

  Future<Uint8List?> _croppedBytes() async {
    final img = _cropImage;
    if (img == null) return _pickedBytes;
    const size = 512.0;
    const view = 240.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
        const Rect.fromLTWH(0, 0, size, size),
        Paint()..color = Colors.white);
    final baseScale = view / (img.width < img.height ? img.width : img.height);
    final scale = baseScale * _cropZoom * (size / view);
    final w = img.width * scale;
    final h = img.height * scale;
    final dx = (size - w) / 2 + _cropOffset.dx * (size / view);
    final dy = (size - h) / 2 + _cropOffset.dy * (size / view);
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromLTWH(dx, dy, w, h),
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    final out = await picture.toImage(size.toInt(), size.toInt());
    final data = await out.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  Future<void> _save() async {
    if (_nameEn.text.trim().isEmpty) {
      showError(context, 'Category name is required');
      return;
    }
    var slug = widget.category?.slug ?? _slug.text.trim();
    if (slug.isEmpty) {
      slug = _nameEn.text
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
    }
    setState(() => _saving = true);
    try {
      var image = _image.text.trim();
      if (_pickedBytes != null) {
        final cropped = await _croppedBytes();
        image = await AdminApi.uploadCategoryImage(
            cropped ?? _pickedBytes!, 'png', 'image/png');
      }
      final category = Category(
        id: widget.category?.id ?? 0,
        nameEn: _nameEn.text.trim(),
        nameBn: _nameBn.text.trim(),
        slug: slug,
        image: image,
        parentId: _parentId,
        imageRadius: _radius.round(),
        visible: _visible,
        position: widget.category?.position ?? 0,
      );
      await AdminApi.saveCategory(category);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.category == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isNew ? 'Add category' : 'Edit category'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FieldLabel('Name (English)', required: true),
              AppTextField(controller: _nameEn, hint: 'Jamdani'),
              const SizedBox(height: AppSpacing.md),
              const FieldLabel('Name (Bangla)'),
              AppTextField(controller: _nameBn, hint: 'জামদানি'),
              const SizedBox(height: AppSpacing.md),
              const FieldLabel('Slug'),
              AppTextField(
                controller: _slug,
                hint: 'jamdani (auto from name if empty)',
                enabled: widget.category == null,
              ),
              const SizedBox(height: AppSpacing.md),
              const FieldLabel('Image URL (or upload below)'),
              AppTextField(
                controller: _image,
                hint: 'assets/images/categories/jamdani.webp',
              ),
              const SizedBox(height: AppSpacing.md),
              const FieldLabel('Parent category (for sub-category)'),
              DropdownButtonFormField<int?>(
                initialValue: _parentId,
                isExpanded: true,
                items: [
                  const DropdownMenuItem<int?>(
                      value: null, child: Text('None — main category')),
                  for (final c in widget.all)
                    if (c.id != widget.category?.id)
                      DropdownMenuItem<int?>(
                          value: c.id, child: Text(c.nameEn)),
                ],
                onChanged: (v) => setState(() => _parentId = v),
              ),
              const SizedBox(height: AppSpacing.md),
              const FieldLabel('Category image'),
              Row(
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: AppColors.accentSoft,
                      borderRadius:
                          BorderRadius.circular(_radius * 0.64),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _pickedBytes != null
                        ? Image.memory(_pickedBytes!, fit: BoxFit.cover)
                        : AppThumb(
                            src: _image.text.trim(),
                            iconSize: 24,
                            fallbackIcon: PhosphorIconsFill.squaresFour,
                            fallbackColor: AppColors.accent,
                          ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: _pickImage,
                    icon: const Icon(PhosphorIconsBold.uploadSimple,
                        size: 18),
                    label: const Text('Upload image'),
                  ),
                ],
              ),
              if (_pickedBytes != null) ...[
                const SizedBox(height: AppSpacing.md),
                const FieldLabel(
                    'Move image inside the circle (drag), zoom with slider'),
                Center(
                  child: GestureDetector(
                    onPanUpdate: (d) =>
                        setState(() => _cropOffset += d.delta),
                    child: ClipOval(
                      child: Container(
                        width: 240,
                        height: 240,
                        color: Colors.white,
                        child: Transform.translate(
                          offset: _cropOffset,
                          child: Transform.scale(
                            scale: _cropZoom,
                            child: Image.memory(_pickedBytes!,
                                fit: BoxFit.cover),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Slider(
                  value: _cropZoom,
                  min: 1,
                  max: 3,
                  divisions: 40,
                  label: '${_cropZoom.toStringAsFixed(1)}x',
                  onChanged: (v) => setState(() => _cropZoom = v),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              FieldLabel(
                  'Image rounded: ${_radius.round()}% (50% = full circle)'),
              Slider(
                value: _radius,
                min: 0,
                max: 50,
                divisions: 50,
                label: '${_radius.round()}%',
                onChanged: (v) => setState(() => _radius = v),
              ),
              const SizedBox(height: AppSpacing.md),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Visible on the shop',
                    style: AppTextStyles.bodyBold),
                value: _visible,
                onChanged: (v) => setState(() => _visible = v),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving
                          ? 'Saving…'
                          : (isNew ? 'Add category' : 'Save changes')),
                    ),
                  ),
                ],
              ),
            ],
        ),
      ),
    );
  }
}
