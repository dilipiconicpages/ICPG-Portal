import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/file_helpers.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';

final staffWhatsappConversationsProvider =
    FutureProvider<List<WhatsappConversationModel>>((ref) {
  return ref.watch(staffRepositoryProvider).getWhatsappConversations();
});

final staffWhatsappThreadProvider =
    FutureProvider.family<WhatsappConversationModel, int>((ref, id) {
  return ref.watch(staffRepositoryProvider).getWhatsappConversation(id);
});

class StaffWhatsappListScreen extends ConsumerWidget {
  const StaffWhatsappListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncConvos = ref.watch(staffWhatsappConversationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('WhatsApp Inbox')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(staffWhatsappConversationsProvider),
        child: asyncConvos.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(staffWhatsappConversationsProvider),
          ),
          data: (convos) {
            if (convos.isEmpty) {
              return const EmptyStateView(
                title: 'No WhatsApp conversations',
                subtitle: 'Incoming and active WhatsApp chats appear here.',
                icon: Icons.chat_bubble_outline,
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: convos.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final c = convos[idx];
                return Card(
                  child: ListTile(
                    onTap: () => context.push('/staff/whatsapp/${c.id}'),
                    leading: CircleAvatar(
                      backgroundColor:
                          AppColors.secondary.withValues(alpha: 0.14),
                      child: const Icon(
                        Icons.chat,
                        color: AppColors.secondary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      c.contactName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      c.lastMessage ?? c.contactPhone ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: c.unreadCount > 0
                        ? CircleAvatar(
                            radius: 12,
                            backgroundColor: AppColors.secondary,
                            child: Text(
                              '${c.unreadCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          )
                        : const Icon(Icons.chevron_right),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class StaffWhatsappChatScreen extends ConsumerStatefulWidget {
  const StaffWhatsappChatScreen({super.key, required this.conversationId});

  final int conversationId;

  @override
  ConsumerState<StaffWhatsappChatScreen> createState() =>
      _StaffWhatsappChatScreenState();
}

class _StaffWhatsappChatScreenState
    extends ConsumerState<StaffWhatsappChatScreen> {
  final _msgCtrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendText() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(staffRepositoryProvider)
          .sendWhatsappMessage(widget.conversationId, text);
      _msgCtrl.clear();
      ref.invalidate(staffWhatsappThreadProvider(widget.conversationId));
      ref.invalidate(staffWhatsappConversationsProvider);
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendMedia() async {
    final file = await FileHelpers.showMediaSourceSheet(context);
    if (file == null || !mounted) return;
    setState(() => _sending = true);
    try {
      await ref.read(staffRepositoryProvider).sendWhatsappMedia(
            widget.conversationId,
            file: file,
            caption: _msgCtrl.text.trim(),
          );
      _msgCtrl.clear();
      ref.invalidate(staffWhatsappThreadProvider(widget.conversationId));
      ref.invalidate(staffWhatsappConversationsProvider);
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncThread =
        ref.watch(staffWhatsappThreadProvider(widget.conversationId));

    return Scaffold(
      appBar: AppBar(
        title: Text(
          asyncThread.asData?.value.contactName ?? 'Conversation',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(
              staffWhatsappThreadProvider(widget.conversationId),
            ),
          ),
        ],
      ),
      body: asyncThread.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(
            staffWhatsappThreadProvider(widget.conversationId),
          ),
        ),
        data: (thread) => Column(
          children: [
            Expanded(
              child: thread.messages.isEmpty
                  ? const EmptyStateView(
                      title: 'No messages yet',
                      icon: Icons.chat_outlined,
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: thread.messages.length,
                      itemBuilder: (context, idx) {
                        final m = thread.messages[idx];
                        return Align(
                          alignment: m.isOutgoing
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.78,
                            ),
                            decoration: BoxDecoration(
                              color: m.isOutgoing
                                  ? AppColors.primary
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: m.isOutgoing
                                  ? null
                                  : Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (m.mediaUrl != null)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      '[Media: ${m.mediaType ?? 'file'}]',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: m.isOutgoing
                                            ? Colors.white70
                                            : AppColors.primary,
                                      ),
                                    ),
                                  ),
                                if (m.body.isNotEmpty)
                                  Text(
                                    m.body,
                                    style: TextStyle(
                                      color: m.isOutgoing
                                          ? Colors.white
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                if (m.createdAt != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    formatDisplayDateTime(m.createdAt),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: m.isOutgoing
                                          ? Colors.white70
                                          : AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: _sending ? null : _sendMedia,
                      icon: const Icon(Icons.attach_file),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Type WhatsApp message...',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _sending ? null : _sendText,
                      icon: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

