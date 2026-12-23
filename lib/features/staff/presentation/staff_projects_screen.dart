import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';

final staffProjectsProvider = FutureProvider<List<ProjectModel>>((ref) {
  return ref.watch(staffRepositoryProvider).getProjects();
});

final staffProjectDetailProvider =
    FutureProvider.family<ProjectModel, int>((ref, id) {
  return ref.watch(staffRepositoryProvider).getProject(id);
});

final staffProjectUpdatesProvider =
    FutureProvider.family<List<ProjectUpdateModel>, int>((ref, id) {
  return ref.watch(staffRepositoryProvider).getProjectUpdates(id);
});

class StaffProjectsListView extends ConsumerWidget {
  const StaffProjectsListView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncProjects = ref.watch(staffProjectsProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(staffProjectsProvider),
      child: asyncProjects.when(
        loading: () => const SkeletonListView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffProjectsProvider),
        ),
        data: (projects) {
          if (projects.isEmpty) {
            return const EmptyStateView(
              title: 'No assigned projects',
              subtitle: 'Projects you are assigned to will appear here.',
              icon: Icons.folder_open_outlined,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: projects.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final p = projects[idx];
              return Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => context.push('/staff/projects/${p.id}'),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                p.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            StatusBadge(status: p.status),
                          ],
                        ),
                        if (p.customerName != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            p.customerName!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        AnimatedProgressBar(progress: p.progress),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${p.progress}% complete',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (p.deadline != null)
                              Text(
                                'Due ${formatDisplayDate(p.deadline)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class StaffProjectDetailScreen extends ConsumerStatefulWidget {
  const StaffProjectDetailScreen({super.key, required this.projectId});

  final int projectId;

  @override
  ConsumerState<StaffProjectDetailScreen> createState() =>
      _StaffProjectDetailScreenState();
}

class _StaffProjectDetailScreenState
    extends ConsumerState<StaffProjectDetailScreen> {
  Future<void> _openPostUpdateDialog() async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    final progressCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Post Progress Update'),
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
                TextFormField(
                  controller: bodyCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Update Details'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: progressCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Progress % (optional)',
                  ),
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
              try {
                await ref.read(staffRepositoryProvider).createProjectUpdate(
                      widget.projectId,
                      title: titleCtrl.text.trim(),
                      body: bodyCtrl.text.trim(),
                      progress: int.tryParse(progressCtrl.text.trim()),
                    );
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              } catch (e) {
                if (ctx.mounted) {
                  showAppSnackBar(ctx, e.toString(), isError: true);
                }
              }
            },
            child: const Text('Post'),
          ),
        ],
      ),
    );

    if (saved == true) {
      ref.invalidate(staffProjectDetailProvider(widget.projectId));
      ref.invalidate(staffProjectUpdatesProvider(widget.projectId));
      ref.invalidate(staffProjectsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncProject =
        ref.watch(staffProjectDetailProvider(widget.projectId));
    final asyncUpdates =
        ref.watch(staffProjectUpdatesProvider(widget.projectId));

    return Scaffold(
      appBar: AppBar(title: const Text('Project Detail')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openPostUpdateDialog,
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('Post Update'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(staffProjectDetailProvider(widget.projectId));
          ref.invalidate(staffProjectUpdatesProvider(widget.projectId));
        },
        child: asyncProject.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () =>
                ref.invalidate(staffProjectDetailProvider(widget.projectId)),
          ),
          data: (project) {
            final updates =
                asyncUpdates.asData?.value ?? project.updates;

            return ListView(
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
                                project.name,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                            StatusBadge(status: project.status),
                          ],
                        ),
                        const SizedBox(height: 10),
                        InfoRow(
                          label: 'Client',
                          value: project.customerName ?? '—',
                        ),
                        InfoRow(
                          label: 'Deadline',
                          value: formatDisplayDate(project.deadline),
                        ),
                        InfoRow(
                          label: 'Progress',
                          value: '${project.progress}%',
                        ),
                        if (project.description != null) ...[
                          const Divider(height: 20),
                          Text(project.description!),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const SectionHeader(title: 'Progress Updates'),
                const SizedBox(height: 8),
                if (updates.isEmpty)
                  const EmptyStateView(
                    title: 'No progress updates yet',
                    subtitle: 'Share project milestones and updates here.',
                    icon: Icons.timeline_outlined,
                  )
                else
                  ...updates.map(
                    (u) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Card(
                        child: ListTile(
                          title: Text(
                            u.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${u.body}\n'
                            '${u.authorName ?? 'Staff'} • ${formatDisplayDateTime(u.createdAt)}',
                          ),
                          isThreeLine: true,
                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: AppColors.danger,
                            ),
                            onPressed: () async {
                              final ok = await showConfirmDialog(
                                context,
                                title: 'Delete Update',
                                message: 'Delete this project update?',
                                confirmLabel: 'Delete',
                                destructive: true,
                              );
                              if (!ok || !context.mounted) return;
                              await ref
                                  .read(staffRepositoryProvider)
                                  .deleteProjectUpdate(widget.projectId, u.id);
                              ref.invalidate(
                                staffProjectUpdatesProvider(widget.projectId),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

