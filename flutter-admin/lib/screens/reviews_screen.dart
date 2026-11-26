// Prime Heaven Admin — Reviews & Q&A.
//
// Two tabs: Reviews and Q&A. The screen returns page content only —
// main.dart wraps it in an AdminScaffold, which already scrolls the
// page, so the tabs switch content in place instead of using a
// TabBarView (a TabBarView needs a fixed height and cannot live inside
// the scaffold's scroll view).
//
// Rating rule: approving a review recomputes the product rating from
// approved reviews only (AdminApi.recomputeProductRating). The same
// recompute runs after rejecting or deleting a review that was already
// approved, so the stored rating never goes stale.
//
// There is no delete action for questions in the API
// (AdminApi has no deleteQuestion), so none is shown here — see the
// note under the Q&A list.

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../models.dart';
import '../services/admin_api.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key});

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  bool _loading = true;
  String? _error;
  List<Review> _reviews = [];
  List<Question> _questions = [];
  String _reviewFilter = 'all';
  String _questionFilter = 'all';
  int _tabIndex = 0;

  static const _reviewStatuses = ['all', 'pending', 'approved', 'rejected'];
  static const _questionStatuses = ['all', 'pending', 'approved', 'hidden'];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final reviews = await AdminApi.listReviews(
          status: _reviewFilter == 'all' ? null : _reviewFilter);
      final questions = await AdminApi.listQuestions(
          status: _questionFilter == 'all' ? null : _questionFilter);
      if (!mounted) return;
      setState(() {
        _reviews = reviews;
        _questions = questions;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _reloadReviews() async {
    try {
      final reviews = await AdminApi.listReviews(
          status: _reviewFilter == 'all' ? null : _reviewFilter);
      if (!mounted) return;
      setState(() => _reviews = reviews);
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Future<void> _reloadQuestions() async {
    try {
      final questions = await AdminApi.listQuestions(
          status: _questionFilter == 'all' ? null : _questionFilter);
      if (!mounted) return;
      setState(() => _questions = questions);
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Future<void> _approveReview(Review review) async {
    if (review.id == null) return;
    try {
      await AdminApi.updateReview(review.id!, status: 'approved');
      await AdminApi.recomputeProductRating(review.productId);
      if (!mounted) return;
      showSuccess(context, 'Review approved and product rating updated');
      await _reloadReviews();
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Future<void> _rejectReview(Review review) async {
    if (review.id == null) return;
    try {
      await AdminApi.updateReview(review.id!, status: 'rejected');
      if (review.status == 'approved') {
        await AdminApi.recomputeProductRating(review.productId);
      }
      if (!mounted) return;
      showSuccess(context, 'Review rejected');
      await _reloadReviews();
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Future<void> _deleteReview(Review review) async {
    if (review.id == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Delete review?',
      body: 'The review by ${review.author} will be removed.',
    );
    if (!ok) return;
    try {
      await AdminApi.deleteReview(review.id!);
      if (review.status == 'approved') {
        await AdminApi.recomputeProductRating(review.productId);
      }
      if (!mounted) return;
      showSuccess(context, 'Review deleted');
      await _reloadReviews();
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Future<void> _replyToReview(Review review) async {
    final replyCtrl = TextEditingController(text: review.reply);
    var saving = false;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title:
              const Text('Reply to review', style: AppText.sectionTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(review.body, style: AppText.bodySm),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Your reply'),
              AppTextField(
                  controller: replyCtrl, hint: 'Write a reply…', maxLines: 4),
            ],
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
                      setDialogState(() => saving = true);
                      try {
                        await AdminApi.updateReview(review.id!,
                            reply: replyCtrl.text.trim());
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } catch (e) {
                        setDialogState(() => saving = false);
                        if (ctx.mounted) showError(ctx, e);
                      }
                    },
              child: const Text('Save reply'),
            ),
          ],
        ),
      ),
    );
    replyCtrl.dispose();
    if (saved == true) {
      if (!mounted) return;
      showSuccess(context, 'Reply saved');
      await _reloadReviews();
    }
  }

  Future<void> _answerQuestion(Question question) async {
    final answerCtrl = TextEditingController(text: question.answer);
    var saving = false;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Answer question', style: AppText.sectionTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(question.question, style: AppText.bodySm),
              const SizedBox(height: AppSpacing.s200),
              const FieldLabel('Your answer', required: true),
              AppTextField(
                  controller: answerCtrl,
                  hint: 'Write an answer…',
                  maxLines: 4),
            ],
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
                      if (answerCtrl.text.trim().isEmpty) return;
                      setDialogState(() => saving = true);
                      try {
                        await AdminApi.updateQuestion(
                          question.id!,
                          answer: answerCtrl.text.trim(),
                          status: 'approved',
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop(true);
                      } catch (e) {
                        setDialogState(() => saving = false);
                        if (ctx.mounted) showError(ctx, e);
                      }
                    },
              child: const Text('Save answer'),
            ),
          ],
        ),
      ),
    );
    answerCtrl.dispose();
    if (saved == true) {
      if (!mounted) return;
      showSuccess(context, 'Answer saved');
      await _reloadQuestions();
    }
  }

  Future<void> _hideQuestion(Question question) async {
    if (question.id == null) return;
    try {
      await AdminApi.updateQuestion(question.id!, status: 'hidden');
      if (!mounted) return;
      showSuccess(context, 'Question hidden');
      await _reloadQuestions();
    } catch (e) {
      if (!mounted) return;
      showError(context, e);
    }
  }

  Widget _filterDropdown({
    required String value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s100),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: AppColors.hairline),
      ),
      child: DropdownButton<String>(
        value: value,
        underline: const SizedBox.shrink(),
        items: options
            .map((s) => DropdownMenuItem(
                  value: s,
                  child: Text(s, style: AppText.bodySm),
                ))
            .toList(),
        onChanged: onChanged,
      ),
    );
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

  Widget _reviewCard(Review review) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _iconTile(PhosphorIconsFill.star),
              const SizedBox(width: AppSpacing.s100),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(review.productName, style: AppText.cardTitle),
                    const SizedBox(height: AppSpacing.s50),
                    Text(
                      '${review.author} · ${timeAgo(review.createdAt)}',
                      style: AppText.caption,
                    ),
                    const SizedBox(height: AppSpacing.s50),
                    Text(
                      '★ ${review.rating}  ·  Rating: ${review.rating}/5',
                      style: AppText.body,
                    ),
                  ],
                ),
              ),
              StatusChip(review.status),
            ],
          ),
          if (review.body.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s100),
            Text(review.body, style: AppText.bodySm),
          ],
          if (review.reply.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s100),
            Container(
              padding: const EdgeInsets.all(AppSpacing.s100),
              decoration: BoxDecoration(
                color: AppColors.raised,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Text('Reply: ${review.reply}',
                  style: AppText.bodySecondary),
            ),
          ],
          const SizedBox(height: AppSpacing.s100),
          Wrap(
            spacing: AppSpacing.s75,
            children: [
              if (review.status != 'approved')
                FilledButton(
                  onPressed: () => _approveReview(review),
                  child: const Text('Approve'),
                ),
              if (review.status != 'rejected')
                OutlinedButton(
                  onPressed: () => _rejectReview(review),
                  child: const Text('Reject'),
                ),
              OutlinedButton(
                onPressed: () => _replyToReview(review),
                child: const Text('Reply'),
              ),
              TextButton(
                onPressed: () => _deleteReview(review),
                child: const Text('Delete',
                    style: TextStyle(color: AppColors.bad)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _questionCard(Question question) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _iconTile(PhosphorIconsFill.chatCircleDots),
              const SizedBox(width: AppSpacing.s100),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(question.productName, style: AppText.cardTitle),
                    const SizedBox(height: AppSpacing.s50),
                    Text(
                      '${question.author} · ${timeAgo(question.createdAt)}',
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
              StatusChip(question.status),
            ],
          ),
          const SizedBox(height: AppSpacing.s100),
          Text(question.question, style: AppText.bodySm),
          if (question.answer.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s100),
            Container(
              padding: const EdgeInsets.all(AppSpacing.s100),
              decoration: BoxDecoration(
                color: AppColors.raised,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Text('Answer: ${question.answer}',
                  style: AppText.bodySecondary),
            ),
          ],
          const SizedBox(height: AppSpacing.s100),
          Wrap(
            spacing: AppSpacing.s75,
            children: [
              FilledButton(
                onPressed: () => _answerQuestion(question),
                child: const Text('Answer'),
              ),
              if (question.status != 'hidden')
                OutlinedButton(
                  onPressed: () => _hideQuestion(question),
                  child: const Text('Hide'),
                ),
            ],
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

    return DefaultTabController(
      length: 2,
      initialIndex: _tabIndex,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TabBar(
            onTap: (i) => setState(() => _tabIndex = i),
            labelStyle: AppText.cardTitle,
            unselectedLabelStyle: AppText.bodySecondary,
            labelColor: AppColors.accent,
            unselectedLabelColor: AppColors.secondary,
            indicatorColor: AppColors.accent,
            tabs: const [
              Tab(text: 'Reviews'),
              Tab(text: 'Q&A'),
            ],
          ),
          const SizedBox(height: AppSpacing.s200),
          if (_tabIndex == 0) ...[
            Row(
              children: [
                const Expanded(
                  child: Text('Reviews', style: AppText.sectionTitle),
                ),
                const Text('Status: ', style: AppText.bodySecondary),
                _filterDropdown(
                  value: _reviewFilter,
                  options: _reviewStatuses,
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _reviewFilter = v);
                    _reloadReviews();
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s200),
            if (_reviews.isEmpty)
              const EmptyState(
                icon: PhosphorIconsFill.star,
                title: 'No reviews yet',
                subtitle: 'Customer reviews will appear here.',
              )
            else
              for (final review in _reviews) ...[
                _reviewCard(review),
                const SizedBox(height: AppSpacing.s100),
              ],
          ] else ...[
            Row(
              children: [
                const Expanded(
                  child: Text('Q&A', style: AppText.sectionTitle),
                ),
                const Text('Status: ', style: AppText.bodySecondary),
                _filterDropdown(
                  value: _questionFilter,
                  options: _questionStatuses,
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _questionFilter = v);
                    _reloadQuestions();
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s200),
            if (_questions.isEmpty)
              const EmptyState(
                icon: PhosphorIconsFill.chatCircleDots,
                title: 'No questions yet',
                subtitle: 'Customer questions will appear here.',
              )
            else
              for (final question in _questions) ...[
                _questionCard(question),
                const SizedBox(height: AppSpacing.s100),
              ],
            const SizedBox(height: AppSpacing.s100),
            const Text(
              'Questions cannot be deleted from the app — no delete action exists in the API.',
              style: AppText.caption,
            ),
          ],
        ],
      ),
    );
  }
}
