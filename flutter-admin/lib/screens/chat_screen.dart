// Prime Heaven Admin — Live Chat.
//
// Two-pane on wide screens (threads left, conversation right), single
// column with back navigation on phones. Chat is stored threads only:
// the provider shows "Not connected yet", so there is no live provider
// here — replies are saved through AdminApi.sendChatReply. No demo data:
// the database starts empty and the empty state says so. Returns only
// page content; main.dart wraps this screen in AdminScaffold.
//
// NOTE: ChatThread has no last-message field (see models.dart), so the
// thread row shows the product name when present, otherwise the phone.

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../models.dart';
import '../services/admin_api.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  List<ChatThread>? _threads;
  String? _threadsError;

  ChatThread? _selected;
  List<ChatMessage>? _messages;
  String? _messagesError;
  bool _loadingMessages = false;

  bool _sending = false;
  final TextEditingController _replyController = TextEditingController();
  final ScrollController _messageScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadThreads();
  }

  @override
  void dispose() {
    _replyController.dispose();
    _messageScroll.dispose();
    super.dispose();
  }

  Future<void> _loadThreads() async {
    setState(() => _threadsError = null);
    try {
      final threads = await AdminApi.listChatThreads();
      if (!mounted) return;
      setState(() {
        _threads = threads;
        // Keep the open thread pointing at its fresh row (unread cleared).
        final selected = _selected;
        if (selected != null) {
          for (final t in threads) {
            if (t.id == selected.id) _selected = t;
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _threadsError = e.toString());
    }
  }

  Future<void> _selectThread(ChatThread thread) async {
    setState(() {
      _selected = thread;
      _messages = null;
      _messagesError = null;
      _loadingMessages = true;
    });
    try {
      final messages = await AdminApi.getChatMessages(thread.id);
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _loadingMessages = false;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messagesError = e.toString();
        _loadingMessages = false;
      });
    }
  }

  void _closeConversation() {
    setState(() {
      _selected = null;
      _messages = null;
      _messagesError = null;
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_messageScroll.hasClients) {
        _messageScroll.jumpTo(_messageScroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _sendReply() async {
    final thread = _selected;
    final body = _replyController.text.trim();
    if (thread == null || body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await AdminApi.sendChatReply(thread.id, body);
      _replyController.clear();
      final messages = await AdminApi.getChatMessages(thread.id);
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _sending = false;
      });
      _scrollToBottom();
      await _loadThreads();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminCard(
          child: Row(
            children: [
              Container(
                width: AppIcons.tile,
                height: AppIcons.tile,
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: BorderRadius.circular(AppRadii.tile),
                ),
                child: const Icon(
                  PhosphorIconsFill.chats,
                  size: AppIcons.size,
                  color: AppColors.accent,
                ),
              ),
              const SizedBox(width: AppSpacing.s100),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Chat provider: Not connected yet',
                        style: AppText.cardTitle),
                    SizedBox(height: 2),
                    Text(
                      'Stored threads only — replies are saved here, no live provider.',
                      style: AppText.bodySecondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.s200),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 700;
            if (wide) {
              return SizedBox(
                height: 640,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 320, child: _buildThreadList()),
                    const VerticalDivider(width: 1),
                    Expanded(child: _buildConversation(showBack: false)),
                  ],
                ),
              );
            }
            if (_selected == null) {
              return SizedBox(height: 640, child: _buildThreadList());
            }
            return SizedBox(
              height: 640,
              child: _buildConversation(showBack: true),
            );
          },
        ),
      ],
    );
  }

  Widget _buildThreadList() {
    if (_threads == null && _threadsError == null) {
      return const LoadingView();
    }
    if (_threadsError != null) {
      return ErrorView(message: _threadsError!, onRetry: _loadThreads);
    }
    final threads = _threads!;
    if (threads.isEmpty) {
      return const EmptyState(
        icon: PhosphorIconsFill.chats,
        title: 'No chats yet',
        subtitle: 'Customer chats will appear here when someone writes in.',
      );
    }
    return ListView.separated(
      itemCount: threads.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) => _threadRow(threads[index]),
    );
  }

  Widget _threadRow(ChatThread thread) {
    final selected = _selected?.id == thread.id;
    final subtitle = thread.productName.isNotEmpty
        ? thread.productName
        : (thread.phone.isEmpty ? 'No phone' : thread.phone);
    return Material(
      color: selected ? AppColors.accentSoft : Colors.transparent,
      child: InkWell(
        onTap: () => _selectThread(thread),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s100),
          child: Row(
            children: [
              Container(
                width: AppIcons.tile,
                height: AppIcons.tile,
                decoration: BoxDecoration(
                  color: AppColors.raised,
                  borderRadius: BorderRadius.circular(AppRadii.tile),
                ),
                child: const Icon(
                  PhosphorIconsFill.user,
                  size: AppIcons.size,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(width: AppSpacing.s100),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      thread.customerName.isEmpty
                          ? 'Customer'
                          : thread.customerName,
                      style: AppText.cardTitle,
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppText.bodySecondary),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(timeAgo(thread.updatedAt), style: AppText.caption),
                  if (thread.unread > 0) ...[
                    const SizedBox(height: 4),
                    Container(
                      constraints: const BoxConstraints(minWidth: 20),
                      height: 20,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${thread.unread}',
                        style: AppText.caption.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConversation({required bool showBack}) {
    final thread = _selected;
    if (thread == null) {
      return const EmptyState(
        icon: PhosphorIconsFill.chatCircleDots,
        title: 'Select a chat',
        subtitle: 'Choose a thread on the left to read and reply.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (showBack)
              IconButton(
                onPressed: _closeConversation,
                icon: const Icon(PhosphorIconsBold.arrowLeft, size: 20),
                tooltip: 'Back to chats',
              ),
            Container(
              width: AppIcons.tile,
              height: AppIcons.tile,
              decoration: BoxDecoration(
                color: AppColors.accentSoft,
                borderRadius: BorderRadius.circular(AppRadii.tile),
              ),
              child: const Icon(
                PhosphorIconsFill.user,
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
                    thread.customerName.isEmpty
                        ? 'Customer'
                        : thread.customerName,
                    style: AppText.cardTitle,
                  ),
                  if (thread.phone.isNotEmpty)
                    Text(thread.phone, style: AppText.caption),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s100),
        const Divider(height: 1),
        Expanded(child: _buildMessages()),
        const SizedBox(height: AppSpacing.s100),
        Row(
          children: [
            Expanded(
              child: AppTextField(
                controller: _replyController,
                hint: 'Type a reply…',
              ),
            ),
            const SizedBox(width: AppSpacing.s75),
            Container(
              width: AppSpacing.s600,
              height: AppSpacing.s600,
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: _sending
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : IconButton(
                      onPressed: _sendReply,
                      icon: const Icon(
                        PhosphorIconsFill.paperPlane,
                        size: AppIcons.size,
                        color: Colors.white,
                      ),
                      tooltip: 'Send reply',
                    ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMessages() {
    if (_loadingMessages) return const LoadingView();
    if (_messagesError != null) {
      final thread = _selected;
      return ErrorView(
        message: _messagesError!,
        onRetry: () {
          if (thread != null) _selectThread(thread);
        },
      );
    }
    final messages = _messages ?? [];
    if (messages.isEmpty) {
      return const EmptyState(
        icon: PhosphorIconsFill.chatCircleDots,
        title: 'No messages yet',
        subtitle: 'Messages in this thread will show here.',
      );
    }
    return ListView.builder(
      controller: _messageScroll,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.s100),
      itemCount: messages.length,
      itemBuilder: (context, index) => _messageBubble(messages[index]),
    );
  }

  Widget _messageBubble(ChatMessage message) {
    final isAdmin = message.sender == 'admin';
    return Align(
      alignment: isAdmin ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        margin: const EdgeInsets.only(bottom: AppSpacing.s75),
        padding: const EdgeInsets.all(AppSpacing.s100),
        decoration: BoxDecoration(
          color: isAdmin ? AppColors.accent : AppColors.raised,
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message.body,
              style: AppText.body.copyWith(
                color: isAdmin ? Colors.white : AppColors.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              timeAgo(message.createdAt),
              style: AppText.caption.copyWith(
                color: isAdmin
                    ? Colors.white.withOpacity(0.8)
                    : AppColors.faint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
