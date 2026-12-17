// Prime Heaven Admin — Homepage content.
//
// Sections in one scroll: banners, announcement ticker + promo cards
// (stored as settings keys), and FAQs. The screen returns page content
// only — main.dart wraps it in an AdminScaffold.
//
// Notes on the data model (see the report for the full list):
//   * Banner has no subtitle column — title, image, link category,
//     position and visibility only.
//   * The ticker / promo keys below are the ones this screen was asked
//     to edit. They are saved verbatim with saveSetting; they are not
//     part of AppSettings.defaults.

import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart' hide Banner;
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../models.dart';
import '../services/admin_api.dart';
import '../theme.dart';
import '../widgets/common.dart';

class HomepageScreen extends StatefulWidget {
  const HomepageScreen({super.key});

  @override
  State<HomepageScreen> createState() => _HomepageScreenState();
}

class _HomepageScreenState extends State<HomepageScreen> {
  bool _loading = true;
  String? _error;
  List<Banner> _banners = [];
  List<Faq> _faqs = [];
  bool _settingsApplied = false;

  final _tickerCtrl = TextEditingController();
  final _promo1TitleCtrl = TextEditingController();
  final _promo1SubCtrl = TextEditingController();
  final _promo2TitleCtrl = TextEditingController();
  final _promo2SubCtrl = TextEditingController();

  bool _savingTicker = false;
  bool _savingPromo = false;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _tickerCtrl.dispose();
    _promo1TitleCtrl.dispose();
    _promo1SubCtrl.dispose();
    _promo2TitleCtrl.dispose();
    _promo2SubCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final banners = await AdminApi.listBanners();
      final faqs = await AdminApi.listFaqs();
      final settings = await AdminApi.getSettings();
      if (!mounted) return;
      setState(() {
        _banners = banners;
        _faqs = faqs;
        _loading = false;
        if (!_settingsApplied) {
          _tickerCtrl.text = settings.get('ticker_text');
          _promo1TitleCtrl.text = settings.get('promo_one_title');
          _promo1SubCtrl.text = settings.get('promo_one_body');
          _promo2TitleCtrl.text = settings.get('promo_two_title');
          _promo2SubCtrl.text = settings.get('promo_two_body');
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

  Future<void> _refreshLists() async {
    try {
      final banners = await AdminApi.listBanners();
      final faqs = await AdminApi.listFaqs();
      if (!mounted) return;
      setState(() {
        _banners = banners;
        _faqs = faqs;
      });
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Banner _copyBanner(Banner b, {bool? visible}) {
    return Banner(
      id: b.id,
      title: b.title,
      image: b.image,
      linkCategory: b.linkCategory,
      linkUrl: b.linkUrl,
      overlayText: b.overlayText,
      textPosition: b.textPosition,
      position: b.position,
      visible: visible ?? b.visible,
    );
  }

  Faq _copyFaq(Faq f, {bool? visible}) {
    return Faq(
      id: f.id,
      question: f.question,
      answer: f.answer,
      position: f.position,
      visible: visible ?? f.visible,
    );
  }

  Future<void> _toggleBanner(Banner banner, bool value) async {
    if (banner.id == null) return;
    try {
      await AdminApi.setBannerVisible(banner.id!, value);
      if (!mounted) return;
      setState(() {
        _banners = _banners
            .map((b) => b.id == banner.id ? _copyBanner(b, visible: value) : b)
            .toList();
      });
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Future<void> _toggleFaq(Faq faq, bool value) async {
    if (faq.id == null) return;
    try {
      await AdminApi.setFaqVisible(faq.id!, value);
      if (!mounted) return;
      setState(() {
        _faqs = _faqs
            .map((f) => f.id == faq.id ? _copyFaq(f, visible: value) : f)
            .toList();
      });
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Future<void> _showBannerDialog({Banner? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final imageCtrl = TextEditingController(text: existing?.image ?? '');
    final linkCtrl =
        TextEditingController(text: existing?.linkCategory ?? '');
    final positionCtrl = TextEditingController(
        text: existing == null ? '0' : existing.position.toString());
    final overlayCtrl =
        TextEditingController(text: existing?.overlayText ?? '');
    final urlCtrl = TextEditingController(text: existing?.linkUrl ?? '');
    var textPosition = existing?.textPosition ?? 'bottom';
    Uint8List? pickedBytes;
    String? pickedExt;
    String? pickedMime;
    var saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add banner' : 'Edit banner',
              style: AppText.sectionTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FieldLabel('Title', required: true),
                AppTextField(controller: titleCtrl, hint: 'Banner title'),
                const SizedBox(height: AppSpacing.s200),
                const FieldLabel('Banner image'),
                const Text(
                  'Size: 1600×900 px recommended (16:9). Minimum 1200×675, maximum 2400×1350, file up to 2 MB. Up to 10 banners.',
                  style: AppText.caption,
                ),
                const SizedBox(height: AppSpacing.s100),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked =
                        await openFile(acceptedTypeGroups: const <XTypeGroup>[
                      XTypeGroup(
                          label: 'Banner image',
                          extensions: <String>[
                            'png',
                            'jpg',
                            'jpeg',
                            'webp'
                          ]),
                    ]);
                    if (picked == null) return;
                    final bytes = await picked.readAsBytes();
                    if (bytes.length > 2 * 1024 * 1024) {
                      if (ctx.mounted) {
                        showError(ctx, 'Image must be 2 MB or smaller');
                      }
                      return;
                    }
                    final ext = picked.name.split('.').last.toLowerCase();
                    setDialogState(() {
                      pickedBytes = bytes;
                      pickedExt = ext == 'jpeg' ? 'jpg' : ext;
                      pickedMime = ext == 'png'
                          ? 'image/png'
                          : (ext == 'webp' ? 'image/webp' : 'image/jpeg');
                    });
                  },
                  icon: const Icon(PhosphorIconsFill.uploadSimple, size: 18),
                  label: Text(pickedBytes == null
                      ? 'Upload banner image'
                      : 'Image selected ✓'),
                ),
                const SizedBox(height: AppSpacing.s100),
                const FieldLabel('Preview (website hero look)'),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (pickedBytes != null)
                          Image.memory(pickedBytes!, fit: BoxFit.cover)
                        else if (imageCtrl.text.trim().startsWith('http'))
                          Image.network(imageCtrl.text.trim(),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                  color: AppColors.accentSoft,
                                  child: const Center(
                                      child: Text('Image load failed'))))
                        else
                          Container(
                            color: AppColors.accentSoft,
                            child: const Center(
                                child: Text('No banner image selected')),
                          ),
                        if (overlayCtrl.text.trim().isNotEmpty)
                          Align(
                            alignment: textPosition == 'top'
                                ? Alignment.topCenter
                                : textPosition == 'center'
                                    ? Alignment.center
                                    : Alignment.bottomCenter,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              color: Colors.black.withValues(alpha: 0.35),
                              child: Text(overlayCtrl.text.trim(),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.s200),
                const FieldLabel('Image URL (optional, if not uploading)'),
                AppTextField(controller: imageCtrl, hint: 'https://…'),
                const SizedBox(height: AppSpacing.s200),
                const FieldLabel('Text on banner (optional)'),
                AppTextField(
                    controller: overlayCtrl, hint: 'Text shown on banner', onChanged: (_) => setDialogState(() {})),
                const SizedBox(height: AppSpacing.s100),
                DropdownButtonFormField<String>(
                  initialValue: textPosition,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(value: 'top', child: Text('Text at top')),
                    DropdownMenuItem(
                        value: 'center', child: Text('Text in middle')),
                    DropdownMenuItem(
                        value: 'bottom', child: Text('Text at bottom')),
                  ],
                  onChanged: (v) =>
                      setDialogState(() => textPosition = v ?? 'bottom'),
                ),
                const SizedBox(height: AppSpacing.s200),
                const FieldLabel('Hyperlink (optional)'),
                AppTextField(
                    controller: urlCtrl,
                    hint: 'https://… (empty = no link)'),
                const SizedBox(height: AppSpacing.s200),
                const FieldLabel('Link category'),
                AppTextField(controller: linkCtrl, hint: 'Category slug'),
                const SizedBox(height: AppSpacing.s200),
                const FieldLabel('Position'),
                AppTextField(
                  controller: positionCtrl,
                  hint: '0',
                  keyboardType: TextInputType.number,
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
                      if (titleCtrl.text.trim().isEmpty) {
                        showError(ctx, 'Banner title is required');
                        return;
                      }
                      if (pickedBytes == null &&
                          imageCtrl.text.trim().isEmpty) {
                        showError(ctx,
                            'Upload a banner image or paste an image URL');
                        return;
                      }
                      setDialogState(() => saving = true);
                      try {
                        var image = imageCtrl.text.trim();
                        if (pickedBytes != null) {
                          image = await AdminApi.uploadBannerImage(
                              pickedBytes!, pickedExt!, pickedMime!);
                        }
                        await AdminApi.saveBanner(Banner(
                          id: existing?.id,
                          title: titleCtrl.text.trim(),
                          image: image,
                          linkUrl: urlCtrl.text.trim(),
                          overlayText: overlayCtrl.text.trim(),
                          textPosition: textPosition,
                          linkCategory: linkCtrl.text.trim().isEmpty
                              ? null
                              : linkCtrl.text.trim(),
                          position:
                              int.tryParse(positionCtrl.text.trim()) ??
                                  (existing?.position ?? 0),
                          visible: existing?.visible ?? true,
                        ));
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } catch (e) {
                        setDialogState(() => saving = false);
                        if (ctx.mounted) showError(ctx, e);
                      }
                    },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    titleCtrl.dispose();
    imageCtrl.dispose();
    linkCtrl.dispose();
    positionCtrl.dispose();
    overlayCtrl.dispose();
    urlCtrl.dispose();
    if (saved == true) {
      if (!mounted) return;
      showSuccess(
          context, existing == null ? 'Banner added' : 'Banner saved');
      await _refreshLists();
    }
  }

  Future<void> _deleteBanner(Banner banner) async {
    if (banner.id == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Delete banner?',
      body: '“${banner.title}” will be removed from the homepage.',
    );
    if (!ok) return;
    try {
      await AdminApi.deleteBanner(banner.id!);
      if (!mounted) return;
      showSuccess(context, 'Banner deleted');
      await _refreshLists();
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Future<void> _showFaqDialog({Faq? existing}) async {
    final questionCtrl =
        TextEditingController(text: existing?.question ?? '');
    final answerCtrl = TextEditingController(text: existing?.answer ?? '');
    final positionCtrl = TextEditingController(
        text: existing == null ? '0' : existing.position.toString());
    var saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add FAQ' : 'Edit FAQ',
              style: AppText.sectionTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const FieldLabel('Question', required: true),
                AppTextField(controller: questionCtrl, hint: 'Question'),
                const SizedBox(height: AppSpacing.s200),
                const FieldLabel('Answer', required: true),
                AppTextField(
                    controller: answerCtrl, hint: 'Answer', maxLines: 4),
                const SizedBox(height: AppSpacing.s200),
                const FieldLabel('Position'),
                AppTextField(
                  controller: positionCtrl,
                  hint: '0',
                  keyboardType: TextInputType.number,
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
                      if (questionCtrl.text.trim().isEmpty) return;
                      setDialogState(() => saving = true);
                      try {
                        await AdminApi.saveFaq(Faq(
                          id: existing?.id,
                          question: questionCtrl.text.trim(),
                          answer: answerCtrl.text.trim(),
                          position:
                              int.tryParse(positionCtrl.text.trim()) ??
                                  (existing?.position ?? 0),
                          visible: existing?.visible ?? true,
                        ));
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } catch (e) {
                        setDialogState(() => saving = false);
                        if (ctx.mounted) showError(ctx, e);
                      }
                    },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    questionCtrl.dispose();
    answerCtrl.dispose();
    positionCtrl.dispose();
    if (saved == true) {
      if (!mounted) return;
      showSuccess(context, existing == null ? 'FAQ added' : 'FAQ saved');
      await _refreshLists();
    }
  }

  Future<void> _deleteFaq(Faq faq) async {
    if (faq.id == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Delete FAQ?',
      body: '“${faq.question}” will be removed.',
    );
    if (!ok) return;
    try {
      await AdminApi.deleteFaq(faq.id!);
      if (!mounted) return;
      showSuccess(context, 'FAQ deleted');
      await _refreshLists();
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Future<void> _saveTicker() async {
    setState(() => _savingTicker = true);
    try {
      await AdminApi.saveSetting('ticker_text', _tickerCtrl.text.trim());
      if (!mounted) return;
      showSuccess(context, 'Ticker text saved');
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _savingTicker = false);
    }
  }

  Future<void> _savePromoCards() async {
    setState(() => _savingPromo = true);
    try {
      await AdminApi.saveSetting(
          'promo_one_title', _promo1TitleCtrl.text.trim());
      await AdminApi.saveSetting(
          'promo_one_body', _promo1SubCtrl.text.trim());
      await AdminApi.saveSetting(
          'promo_two_title', _promo2TitleCtrl.text.trim());
      await AdminApi.saveSetting(
          'promo_two_body', _promo2SubCtrl.text.trim());
      if (!mounted) return;
      showSuccess(context, 'Promo cards saved');
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    } finally {
      if (mounted) setState(() => _savingPromo = false);
    }
  }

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

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null) {
      return ErrorView(message: _error!, onRetry: _loadAll);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Banners',
          subtitle: 'Hero banners (1600×900, up to 10). Drag to reorder.',
          trailing: FilledButton.icon(
            onPressed: _banners.length >= 10
                ? null
                : () => _showBannerDialog(),
            icon: const Icon(PhosphorIconsFill.plus, size: 18),
            label: const Text('Add banner'),
          ),
        ),
        if (_banners.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.image,
            title: 'Built-in hero is showing on the website',
            subtitle:
                'No uploaded banner yet, so the website shows its built-in hero photos. Add a banner here and it will replace the built-in hero.',
          )
        else
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            onReorder: (oldIndex, newIndex) async {
              setState(() {
                if (newIndex > oldIndex) newIndex -= 1;
                final item = _banners.removeAt(oldIndex);
                _banners.insert(newIndex, item);
              });
              try {
                for (var i = 0; i < _banners.length; i++) {
                  final b = _banners[i];
                  if (b.id != null && b.position != i) {
                    await AdminApi.saveBanner(Banner(
                      id: b.id,
                      title: b.title,
                      image: b.image,
                      linkCategory: b.linkCategory,
                      linkUrl: b.linkUrl,
                      overlayText: b.overlayText,
                      textPosition: b.textPosition,
                      position: i,
                      visible: b.visible,
                    ));
                  }
                }
                if (mounted) showSuccess(context, 'Banner order saved');
              } catch (e) {
                if (mounted) showError(context, e);
              }
            },
            children: [
              for (final banner in _banners)
                Padding(
                  key: ValueKey(banner.id ?? banner.title),
                  padding:
                      const EdgeInsets.only(bottom: AppSpacing.s100),
                  child: AdminCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 96,
                      height: 54,
                      child: banner.image.startsWith('http')
                          ? Image.network(banner.image,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  _iconTile(PhosphorIconsFill.image))
                          : _iconTile(PhosphorIconsFill.image),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s100),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(banner.title, style: AppText.cardTitle),
                        if (banner.image.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.s50),
                          Text(
                            banner.image,
                            style: AppText.bodySecondary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.s50),
                        Text(
                          [
                            if ((banner.linkCategory ?? '').isNotEmpty)
                              'Link: ${banner.linkCategory}',
                            'Position: ${banner.position}',
                          ].join('  ·  '),
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: banner.visible,
                    activeColor: AppColors.accent,
                    onChanged: (v) => _toggleBanner(banner, v),
                  ),
                  IconButton(
                    onPressed: () => _showBannerDialog(existing: banner),
                    icon: const Icon(PhosphorIconsFill.pencilSimple,
                        size: AppIcons.size),
                    tooltip: 'Edit banner',
                  ),
                  IconButton(
                    onPressed: () => _deleteBanner(banner),
                    icon: const Icon(PhosphorIconsFill.trash,
                        size: AppIcons.size, color: AppColors.bad),
                    tooltip: 'Delete banner',
                  ),
                ],
              ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.s200),
        const SectionHeader(
          title: 'Announcement ticker',
          subtitle: 'The scrolling Bangla announcement line above search.',
        ),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FieldLabel('Ticker text'),
              AppTextField(controller: _tickerCtrl, hint: 'ঘোষণা'),
              const SizedBox(height: AppSpacing.s200),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _savingTicker ? null : _saveTicker,
                  child: Text(_savingTicker ? 'Saving…' : 'Save ticker'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s300),
        const SectionHeader(
          title: 'Promo cards',
          subtitle: 'The two promo cards on the homepage.',
        ),
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FieldLabel('Promo card 1 title'),
              AppTextField(controller: _promo1TitleCtrl, hint: 'Title'),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Promo card 1 subtitle'),
              AppTextField(controller: _promo1SubCtrl, hint: 'Subtitle'),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Promo card 2 title'),
              AppTextField(controller: _promo2TitleCtrl, hint: 'Title'),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Promo card 2 subtitle'),
              AppTextField(controller: _promo2SubCtrl, hint: 'Subtitle'),
              const SizedBox(height: AppSpacing.s200),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _savingPromo ? null : _savePromoCards,
                  child:
                      Text(_savingPromo ? 'Saving…' : 'Save promo cards'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s300),
        SectionHeader(
          title: 'FAQs',
          subtitle: 'Questions and answers shown on the storefront.',
          trailing: FilledButton.icon(
            onPressed: () => _showFaqDialog(),
            icon: const Icon(PhosphorIconsFill.plus, size: 18),
            label: const Text('Add FAQ'),
          ),
        ),
        if (_faqs.isEmpty)
          const EmptyState(
            icon: PhosphorIconsFill.question,
            title: 'No FAQs yet',
            subtitle: 'Add a question and answer to show it on the site.',
          )
        else
          for (final faq in _faqs) ...[
            AdminCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _iconTile(PhosphorIconsFill.question),
                  const SizedBox(width: AppSpacing.s100),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(faq.question, style: AppText.cardTitle),
                        if (faq.answer.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.s50),
                          Text(faq.answer, style: AppText.bodySm),
                        ],
                        const SizedBox(height: AppSpacing.s50),
                        Text('Position: ${faq.position}',
                            style: AppText.caption),
                      ],
                    ),
                  ),
                  Switch(
                    value: faq.visible,
                    activeColor: AppColors.accent,
                    onChanged: (v) => _toggleFaq(faq, v),
                  ),
                  IconButton(
                    onPressed: () => _showFaqDialog(existing: faq),
                    icon: const Icon(PhosphorIconsFill.pencilSimple,
                        size: AppIcons.size),
                    tooltip: 'Edit FAQ',
                  ),
                  IconButton(
                    onPressed: () => _deleteFaq(faq),
                    icon: const Icon(PhosphorIconsFill.trash,
                        size: AppIcons.size, color: AppColors.bad),
                    tooltip: 'Delete FAQ',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s100),
          ],
      ],
    );
  }
}
