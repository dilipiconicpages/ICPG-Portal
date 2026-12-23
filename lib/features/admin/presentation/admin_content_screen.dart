import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/file_helpers.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';

final adminContentProvider = FutureProvider<List<ContentPostModel>>((ref) {
  return ref.watch(adminRepositoryProvider).getContentPosts();
});

final adminContentDetailProvider =
    FutureProvider.family<ContentPostModel, int>((ref, id) {
  return ref.watch(adminRepositoryProvider).getContentPost(id);
});

class AdminContentScreen extends ConsumerWidget {
  const AdminContentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncPosts = ref.watch(adminContentProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreatePost(context, ref),
        icon: const Icon(Icons.post_add),
        label: const Text('New Post'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(adminContentProvider),
        child: asyncPosts.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(adminContentProvider),
          ),
          data: (posts) {
            if (posts.isEmpty) {
              return const EmptyStateView(
                title: 'No content posts scheduled',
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
                    onTap: () => context.push('/admin/content/${p.id}'),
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

  Future<void> _openCreatePost(BuildContext context, WidgetRef ref) async {
    final formKey = GlobalKey<FormState>();
    final titleCtrl = TextEditingController();
    final captionCtrl = TextEditingController();
    String platform = 'instagram';
    final lookups = ref.read(adminLookupsProvider).asData?.value;
    int? brandId = lookups?.brands.firstOrNull?.id;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Content Post'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: platform,
                  decoration: const InputDecoration(labelText: 'Platform'),
                  items: const [
                    DropdownMenuItem(
                      value: 'instagram',
                      child: Text('Instagram'),
                    ),
                    DropdownMenuItem(
                      value: 'facebook',
                      child: Text('Facebook'),
                    ),
                    DropdownMenuItem(
                      value: 'linkedin',
                      child: Text('LinkedIn'),
                    ),
                    DropdownMenuItem(value: 'tiktok', child: Text('TikTok')),
                  ],
                  onChanged: (v) => platform = v ?? 'instagram',
                ),
                if (lookups != null && lookups.brands.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: brandId,
                    decoration: const InputDecoration(labelText: 'Brand'),
                    items: lookups.brands
                        .map(
                          (b) => DropdownMenuItem(
                            value: b.id,
                            child: Text(b.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => brandId = v,
                  ),
                ],
                const SizedBox(height: 10),
                TextFormField(
                  controller: captionCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Caption'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              await ref.read(adminRepositoryProvider).createContentPost(
                    title: titleCtrl.text.trim(),
                    platform: platform,
                    caption: captionCtrl.text.trim(),
                    brandId: brandId,
                  );
              if (ctx.mounted) Navigator.of(ctx).pop(true);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (created == true) ref.invalidate(adminContentProvider);
  }
}

class AdminContentDetailScreen extends ConsumerWidget {
  const AdminContentDetailScreen({super.key, required this.postId});

  final int postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncPost = ref.watch(adminContentDetailProvider(postId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Content Post'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.danger),
            onPressed: () async {
              final ok = await showConfirmDialog(
                context,
                title: 'Delete Post',
                message: 'Delete this content post?',
                confirmLabel: 'Delete',
                destructive: true,
              );
              if (!ok || !context.mounted) return;
              await ref
                  .read(adminRepositoryProvider)
                  .deleteContentPost(postId);
              ref.invalidate(adminContentProvider);
              if (context.mounted) context.pop();
            },
          ),
        ],
      ),
      body: asyncPost.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(adminContentDetailProvider(postId)),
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
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: () async {
                            await ref
                                .read(adminRepositoryProvider)
                                .submitContentForReview(postId);
                            ref.invalidate(adminContentDetailProvider(postId));
                            ref.invalidate(adminContentProvider);
                          },
                          child: const Text('Submit Review'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 42),
                          ),
                          onPressed: () async {
                            await ref
                                .read(adminRepositoryProvider)
                                .reviewContent(postId, decision: 'approved');
                            ref.invalidate(adminContentDetailProvider(postId));
                            ref.invalidate(adminContentProvider);
                          },
                          child: const Text('Approve'),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            await ref
                                .read(adminRepositoryProvider)
                                .publishContent(postId);
                            ref.invalidate(adminContentDetailProvider(postId));
                            ref.invalidate(adminContentProvider);
                          },
                          child: const Text('Mark Published'),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now(),
                              firstDate: DateTime.now(),
                              lastDate: DateTime(2030),
                            );
                            if (picked == null) return;
                            await ref
                                .read(adminRepositoryProvider)
                                .rescheduleContent(
                                  postId,
                                  picked.toIso8601String(),
                                );
                            ref.invalidate(adminContentDetailProvider(postId));
                            ref.invalidate(adminContentProvider);
                          },
                          child: const Text('Reschedule'),
                        ),
                      ],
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
                await ref
                    .read(adminRepositoryProvider)
                    .uploadContentMedia(postId, file);
                ref.invalidate(adminContentDetailProvider(postId));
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
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.download_outlined),
                            onPressed: () => FileHelpers.downloadAndShare(
                              context,
                              apiClient: ref.read(apiClientProvider),
                              endpoint:
                                  ApiEndpoints.adminContentMediaDownload(m.id),
                              fileName: m.fileName,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AppColors.danger,
                            ),
                            onPressed: () async {
                              await ref
                                  .read(adminRepositoryProvider)
                                  .deleteContentMedia(m.id);
                              ref.invalidate(adminContentDetailProvider(postId));
                            },
                          ),
                        ],
                      ),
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

