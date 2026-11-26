// Prime Heaven Admin — Categories.
//
// Grid of category cards with product counts. Show/hide toggle saves
// immediately (same as the web admin). Add / edit / delete. The web
// admin's 11 demo categories are NOT seeded — the live database starts
// empty and Jabir adds his own.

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
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => _CategoryFormDialog(category: category),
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
          GridView.count(
            crossAxisCount: columns,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: AppSpacing.md,
            crossAxisSpacing: AppSpacing.md,
            childAspectRatio: 1.15,
            children: [
              for (final c in _categories)
                _CategoryCard(
                  category: c,
                  onToggle: (v) => _toggleVisible(c, v),
                  onEdit: () => _openForm(category: c),
                  onDelete: () => _delete(c),
                ),
            ],
          ),
      ],
    );
  }
}

class _CategoryCard extends StatelessWidget {
  final Category category;
  final ValueChanged<bool> onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  const _CategoryCard({
    required this.category,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: AppSpacing.iconTile,
                height: AppSpacing.iconTile,
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(AppRadii.md),
                ),
                clipBehavior: Clip.antiAlias,
                child: category.image.isEmpty
                    ? const Icon(PhosphorIconsFill.squaresFour,
                        size: AppSpacing.iconSize,
                        color: AppColors.accent)
                    : Image.asset(
                        category.image,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                            PhosphorIconsFill.squaresFour,
                            size: AppSpacing.iconSize,
                            color: AppColors.accent),
                      ),
              ),
              const Spacer(),
              IconButton(
                onPressed: onEdit,
                icon: const Icon(PhosphorIconsBold.pencilSimple, size: 18),
                tooltip: 'Edit',
              ),
              IconButton(
                onPressed: onDelete,
                icon: const Icon(PhosphorIconsBold.trash,
                    size: 18, color: AppColors.bad),
                tooltip: 'Delete',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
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
            '${category.productCount} products',
            style: AppTextStyles.caption,
          ),
          const Spacer(),
          Row(
            children: [
              Text(category.visible ? 'Shown' : 'Hidden',
                  style: AppTextStyles.label),
              const Spacer(),
              Switch(
                value: category.visible,
                onChanged: onToggle,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryFormDialog extends StatefulWidget {
  final Category? category;
  const _CategoryFormDialog({required this.category});

  @override
  State<_CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<_CategoryFormDialog> {
  late final TextEditingController _nameEn;
  late final TextEditingController _nameBn;
  late final TextEditingController _slug;
  late final TextEditingController _image;
  late bool _visible;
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
  }

  @override
  void dispose() {
    _nameEn.dispose();
    _nameBn.dispose();
    _slug.dispose();
    _image.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_nameEn.text.trim().isEmpty) {
      showError(context, 'Category name is required');
      return;
    }
    var slug = _slug.text.trim();
    if (slug.isEmpty) {
      slug = _nameEn.text
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
    }
    setState(() => _saving = true);
    try {
      final category = Category(
        id: widget.category?.id ?? 0,
        nameEn: _nameEn.text.trim(),
        nameBn: _nameBn.text.trim(),
        slug: slug,
        image: _image.text.trim(),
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
    return AlertDialog(
      title: Text(isNew ? 'Add category' : 'Edit category',
          style: AppTextStyles.sectionTitle),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
              ),
              const SizedBox(height: AppSpacing.md),
              const FieldLabel('Image (bundled asset path)'),
              AppTextField(
                controller: _image,
                hint: 'assets/images/categories/jamdani.webp',
              ),
              const SizedBox(height: AppSpacing.md),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Visible on the shop',
                    style: AppTextStyles.bodyBold),
                value: _visible,
                onChanged: (v) => setState(() => _visible = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(isNew ? 'Add category' : 'Save changes'),
        ),
      ],
    );
  }
}
