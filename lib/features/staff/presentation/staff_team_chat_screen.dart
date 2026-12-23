import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../auth/presentation/auth_provider.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';

final staffTeamChatThreadsProvider =
    FutureProvider<List<TeamChatThreadModel>>((ref) {
  return ref.watch(staffRepositoryProvider).getTeamChatThreads();
});

final staffTeamChatMessagesProvider =
    FutureProvider.family<List<TeamChatMessageModel>, int>((ref, userId) {
  final currentUserId = ref.watch(authProvider).user?.id;
  return ref
      .watch(staffRepositoryProvider)
      .getTeamChatMessages(userId, currentUserId: currentUserId);
});

class StaffTeamChatListScreen extends ConsumerWidget {
  const StaffTeamChatListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncThreads = ref.watch(staffTeamChatThreadsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Team Chat')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(staffTeamChatThreadsProvider),
        child: asyncThreads.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(staffTeamChatThreadsProvider),
          ),
          data: (threads) {
            if (threads.isEmpty) {
              return const EmptyStateView(
                title: 'No team chats yet',
                subtitle: '1-to-1 team conversations will appear here.',
                icon: Icons.forum_outlined,
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: threads.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final t = threads[idx];
                return Card(
                  child: ListTile(
                    onTap: () => context.push(
                      '/staff/team-chat/${t.userId}?name=${Uri.encodeComponent(t.name)}',
                    ),
                    leading: CircleAvatar(
                      backgroundColor:
                          AppColors.primary.withValues(alpha: 0.12),
                      child: Text(
                        t.name.isNotEmpty ? t.name[0].toUpperCase() : 'T',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    title: Text(
                      t.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      t.lastMessage ?? 'Tap to open conversation',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: t.unreadCount > 0
                        ? CircleAvatar(
                            radius: 12,
                            backgroundColor: AppColors.primary,
                            child: Text(
                              '${t.unreadCount}',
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

class StaffTeamChatThreadScreen extends ConsumerStatefulWidget {
  const StaffTeamChatThreadScreen({
    super.key,
    required this.userId,
    this.peerName,
  });

  final int userId;
  final String? peerName;

  @override
  ConsumerState<StaffTeamChatThreadScreen> createState() =>
      _StaffTeamChatThreadScreenState();
}

class _StaffTeamChatThreadScreenState
    extends ConsumerState<StaffTeamChatThreadScreen> {
  final _msgCtrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(staffRepositoryProvider)
          .sendTeamChatMessage(widget.userId, text);
      _msgCtrl.clear();
      ref.invalidate(staffTeamChatMessagesProvider(widget.userId));
      ref.invalidate(staffTeamChatThreadsProvider);
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncMessages =
        ref.watch(staffTeamChatMessagesProvider(widget.userId));

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.peerName ?? 'Team Chat'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.invalidate(staffTeamChatMessagesProvider(widget.userId)),
          ),
        ],
      ),
      body: asyncMessages.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () =>
              ref.invalidate(staffTeamChatMessagesProvider(widget.userId)),
        ),
        data: (messages) => Column(
          children: [
            Expanded(
              child: messages.isEmpty
                  ? const EmptyStateView(
                      title: 'No messages yet',
                      icon: Icons.chat_bubble_outline,
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, idx) {
                        final m = messages[idx];
                        return Align(
                          alignment: m.isMine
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
                              color: m.isMine
                                  ? AppColors.primary
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: m.isMine
                                  ? null
                                  : Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.body,
                                  style: TextStyle(
                                    color: m.isMine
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
                                      color: m.isMine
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
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Type a message...',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _sending ? null : _send,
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

