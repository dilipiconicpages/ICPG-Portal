import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/file_helpers.dart';
import '../../admin/domain/admin_models.dart';
import '../data/staff_repository.dart';

final staffContentProvider = FutureProvider<List<ContentPostModel>>((ref) {
  return ref.watch(staffRepositoryProvider).getContentPosts();
});

final staffContentDetailProvider =
    FutureProvider.family<ContentPostModel, int>((ref, id) {
  return ref.watch(staffRepositoryProvider).getContentPost(id);
});

class StaffContentListScreen extends ConsumerWidget {
  const StaffContentListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncPosts = ref.watch(staffContentProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Content Calendar')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(staffContentProvider),
        child: asyncPosts.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(staffContentProvider),
          ),
          data: (posts) {
            if (posts.isEmpty) {
              return const EmptyStateView(
                title: 'No content posts',
                subtitle: 'Scheduled social content posts will appear here.',
                icon: Icons.calendar_month_outlined,
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: posts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final p = posts[idx];
                return Card(
                  child: ListTile(
                    onTap: () => context.push('/staff/content/${p.id}'),
                    title: Text(
                      p.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${p.platform ?? 'Social'} • ${formatDisplayDateTime(p.scheduledAt)}',
                    ),
                    trailing: StatusBadge(status: p.status),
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

class StaffContentDetailScreen extends ConsumerWidget {
  const StaffContentDetailScreen({super.key, required this.postId});

  final int postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncPost = ref.watch(staffContentDetailProvider(postId));

    return Scaffold(
      appBar: AppBar(title: const Text('Content Post')),
      body: asyncPost.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffContentDetailProvider(postId)),
        ),
        data: (post) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            post.title,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        StatusBadge(status: post.status),
                      ],
                    ),
                    const SizedBox(height: 8),
                    InfoRow(label: 'Platform', value: post.platform ?? '—'),
                    InfoRow(label: 'Brand', value: post.brandName ?? '—'),
                    InfoRow(
                      label: 'Scheduled',
                      value: formatDisplayDateTime(post.scheduledAt),
                    ),
                    if (post.caption != null) ...[
                      const Divider(height: 20),
                      Text(post.caption!),
                    ],
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 42),
                      ),
                      onPressed: () async {
                        try {
                          await ref
                              .read(staffRepositoryProvider)
                              .submitContentForReview(postId);
                          ref.invalidate(staffContentDetailProvider(postId));
                          ref.invalidate(staffContentProvider);
                          if (context.mounted) {
                            showAppSnackBar(context, 'Submitted for review.');
                          }
                        } catch (e) {
                          if (context.mounted) {
                            showAppSnackBar(
                              context,
                              e.toString(),
                              isError: true,
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.rate_review_outlined, size: 18),
                      label: const Text('Submit for Review'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            SectionHeader(
              title: 'Media Attachments',
              actionLabel: 'Upload',
              onAction: () async {
                final file = await FileHelpers.showMediaSourceSheet(context);
                if (file == null) return;
                try {
                  await ref
                      .read(staffRepositoryProvider)
                      .uploadContentMedia(postId, file);
                  ref.invalidate(staffContentDetailProvider(postId));
                } catch (e) {
                  if (context.mounted) {
                    showAppSnackBar(context, e.toString(), isError: true);
                  }
                }
              },
            ),
            const SizedBox(height: 8),
            if (post.media.isEmpty)
              const Text(
                'No media attached.',
                style: TextStyle(color: AppColors.textMuted),
              )
            else
              ...post.media.map(
                (m) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.perm_media_outlined),
                      title: Text(m.fileName),
                      subtitle: Text(m.mimeType ?? ''),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

