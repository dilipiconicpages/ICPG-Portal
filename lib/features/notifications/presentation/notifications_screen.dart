import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../auth/presentation/auth_provider.dart';
import '../data/notifications_repository.dart';
import '../domain/notification_model.dart';

final unreadNotificationsCountProvider = FutureProvider<int>((ref) async {
  final auth = ref.watch(authProvider);
  if (!auth.isAuthenticated) return 0;
  return ref.watch(notificationsRepositoryProvider).getUnreadCount();
});

class NotificationsState {
  const NotificationsState({
    this.items = const [],
    this.currentPage = 1,
    this.hasMore = false,
    this.loadingMore = false,
  });

  final List<NotificationItem> items;
  final int currentPage;
  final bool hasMore;
  final bool loadingMore;

  NotificationsState copyWith({
    List<NotificationItem>? items,
    int? currentPage,
    bool? hasMore,
    bool? loadingMore,
  }) {
    return NotificationsState(
      items: items ?? this.items,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
    );
  }
}

final notificationsProvider = AsyncNotifierProvider<NotificationsNotifier,
    NotificationsState>(NotificationsNotifier.new);

class NotificationsNotifier extends AsyncNotifier<NotificationsState> {
  @override
  Future<NotificationsState> build() async {
    final res =
        await ref.read(notificationsRepositoryProvider).getNotifications(page: 1);
    return NotificationsState(
      items: res.items,
      currentPage: res.meta.currentPage,
      hasMore: res.meta.hasMore,
    );
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final res = await ref
          .read(notificationsRepositoryProvider)
          .getNotifications(page: 1);
      ref.invalidate(unreadNotificationsCountProvider);
      return NotificationsState(
        items: res.items,
        currentPage: res.meta.currentPage,
        hasMore: res.meta.hasMore,
      );
    });
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (current == null || !current.hasMore || current.loadingMore) return;

    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final res = await ref
          .read(notificationsRepositoryProvider)
          .getNotifications(page: current.currentPage + 1);
      state = AsyncData(
        current.copyWith(
          items: [...current.items, ...res.items],
          currentPage: res.meta.currentPage,
          hasMore: res.meta.hasMore,
          loadingMore: false,
        ),
      );
    } catch (_) {
      state = AsyncData(current.copyWith(loadingMore: false));
    }
  }

  Future<void> markAllRead() async {
    await ref.read(notificationsRepositoryProvider).markAllRead();
    final current = state.asData?.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        items: [for (final item in current.items) item.copyWith(isRead: true)],
      ),
    );
    ref.invalidate(unreadNotificationsCountProvider);
  }

  Future<void> toggleRead(NotificationItem item) async {
    final repo = ref.read(notificationsRepositoryProvider);
    if (item.isRead) {
      await repo.markUnread(item.id);
    } else {
      await repo.markRead(item.id);
    }
    final current = state.asData?.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        items: [
          for (final n in current.items)
            if (n.id == item.id) n.copyWith(isRead: !item.isRead) else n,
        ],
      ),
    );
    ref.invalidate(unreadNotificationsCountProvider);
  }

  Future<void> remove(String id) async {
    await ref.read(notificationsRepositoryProvider).deleteNotification(id);
    final current = state.asData?.value;
    if (current == null) return;
    state = AsyncData(
      current.copyWith(
        items: current.items.where((n) => n.id != id).toList(),
      ),
    );
    ref.invalidate(unreadNotificationsCountProvider);
  }
}

class NotificationBellButton extends ConsumerWidget {
  const NotificationBellButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationsCountProvider).asData?.value ?? 0;

    return IconButton(
      tooltip: 'Notifications',
      onPressed: () => context.push('/notifications'),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 99 ? '99+' : '$unread'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncItems = ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: () async {
              try {
                await ref.read(notificationsProvider.notifier).markAllRead();
              } catch (e) {
                if (context.mounted) {
                  showAppSnackBar(context, e.toString(), isError: true);
                }
              }
            },
            child: const Text('Mark all read'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(notificationsProvider.notifier).refresh(),
        child: asyncItems.when(
          loading: () => const SkeletonListView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.read(notificationsProvider.notifier).refresh(),
          ),
          data: (notifState) {
            final items = notifState.items;
            if (items.isEmpty) {
              return const EmptyStateView(
                title: 'You are all caught up',
                subtitle: 'No notifications at the moment.',
                icon: Icons.notifications_none_outlined,
              );
            }
            return NotificationListener<ScrollNotification>(
              onNotification: (scroll) {
                if (scroll.metrics.pixels >=
                    scroll.metrics.maxScrollExtent - 200) {
                  ref.read(notificationsProvider.notifier).loadMore();
                }
                return false;
              },
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: items.length + (notifState.loadingMore ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  if (index >= items.length) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final item = items[index];
                return Dismissible(
                  key: ValueKey(item.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    decoration: BoxDecoration(
                      color: AppColors.danger,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(Icons.delete_outline, color: Colors.white),
                  ),
                  onDismissed: (_) {
                    HapticFeedback.mediumImpact();
                    ref.read(notificationsProvider.notifier).remove(item.id);
                  },
                  child: Card(
                    color: item.isRead
                        ? AppColors.surface
                        : AppColors.primary.withValues(alpha: 0.05),
                    child: ListTile(
                      onTap: () => ref
                          .read(notificationsProvider.notifier)
                          .toggleRead(item),
                      leading: CircleAvatar(
                        backgroundColor: item.isRead
                            ? AppColors.surfaceMuted
                            : AppColors.primary.withValues(alpha: 0.14),
                        child: Icon(
                          item.isRead
                              ? Icons.notifications_none
                              : Icons.notifications_active,
                          color: item.isRead
                              ? AppColors.textMuted
                              : AppColors.primary,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        item.title,
                        style: TextStyle(
                          fontWeight:
                              item.isRead ? FontWeight.w500 : FontWeight.w700,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (item.body.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(item.body),
                          ],
                          if (item.createdAt != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              formatDisplayDateTime(item.createdAt),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                      trailing: IconButton(
                        tooltip: item.isRead ? 'Mark unread' : 'Mark read',
                        icon: Icon(
                          item.isRead
                              ? Icons.mark_email_unread_outlined
                              : Icons.done_all,
                          size: 18,
                        ),
                        onPressed: () => ref
                            .read(notificationsProvider.notifier)
                            .toggleRead(item),
                      ),
                    ),
                  ),
                );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

