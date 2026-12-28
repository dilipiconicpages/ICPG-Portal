import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/file_helpers.dart';
import '../../admin/data/admin_repository.dart';
import '../../admin/domain/admin_models.dart';
import '../../auth/presentation/auth_provider.dart';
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

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Content Calendar'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Calendar'),
              Tab(text: 'Dashboard'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _showNewPostSheet(context, ref),
          icon: const Icon(Icons.add),
          label: const Text('New Post'),
        ),
        body: RefreshIndicator(
          onRefresh: () async => ref.invalidate(staffContentProvider),
          child: asyncPosts.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorStateView(
              error: e,
              onRetry: () => ref.invalidate(staffContentProvider),
            ),
            data: (posts) => TabBarView(
              children: [
                _ContentCalendarTab(posts: posts),
                _ContentDashboardTab(posts: posts),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showNewPostSheet(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const _NewContentPostScreen(),
      ),
    );
  }
}

class _NewContentPostScreen extends ConsumerStatefulWidget {
  const _NewContentPostScreen();

  @override
  ConsumerState<_NewContentPostScreen> createState() =>
      _NewContentPostScreenState();
}

class _NewContentPostScreenState extends ConsumerState<_NewContentPostScreen> {
  final _titleCtrl = TextEditingController();
  final _captionCtrl = TextEditingController();
  final _hashtagsCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _driveCtrl = TextEditingController();

  String _format = 'Single Image';
  final Set<String> _platforms = {'Instagram'};
  DateTime? _scheduledDate;
  TimeOfDay _scheduledTime = const TimeOfDay(hour: 18, minute: 0);
  String _status = 'draft';
  bool _requireApproval = true;
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _captionCtrl.dispose();
    _hashtagsCtrl.dispose();
    _notesCtrl.dispose();
    _driveCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      showAppSnackBar(context, 'Title is required.', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      String? scheduledAt;
      if (_scheduledDate != null) {
        final d = _scheduledDate!;
        final hh = _scheduledTime.hour.toString().padLeft(2, '0');
        final mm = _scheduledTime.minute.toString().padLeft(2, '0');
        scheduledAt =
            '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} $hh:$mm:00';
      }
      await ref.read(adminRepositoryProvider).createContentPost(
            title: title,
            platform: _platforms.isNotEmpty
                ? _platforms.first.toLowerCase()
                : 'instagram',
            caption: _captionCtrl.text.trim().isNotEmpty
                ? _captionCtrl.text.trim()
                : null,
            scheduledAt: scheduledAt,
          );
      ref.invalidate(staffContentProvider);
      if (mounted) {
        Navigator.pop(context);
        showAppSnackBar(context, 'Content post created.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showAppSnackBar(context, e.toString(), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const allPlatforms = [
      'Instagram',
      'Facebook',
      'LinkedIn',
      'X (Twitter)',
      'YouTube',
      'Pinterest',
      'TikTok',
      'Threads',
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('New content post')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(title: 'Content details'),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _format,
                    decoration:
                        const InputDecoration(labelText: 'Post format *'),
                    items: const [
                      'Single Image',
                      'Carousel',
                      'Video / Reel',
                      'Story',
                      'Text Post',
                    ]
                        .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _format = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Title *',
                      hintText: 'e.g. Diwali festive offer carousel',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Publish to platforms',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: allPlatforms.map((p) {
                      final selected = _platforms.contains(p);
                      return FilterChip(
                        label: Text(p),
                        selected: selected,
                        onSelected: (v) => setState(() {
                          if (v) {
                            _platforms.add(p);
                          } else {
                            _platforms.remove(p);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _captionCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Caption',
                      hintText:
                          'Write the caption copy, call to action and promotional text...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _hashtagsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Hashtags',
                      hintText: '#Marketing #Campaign #Brand',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Internal notes',
                      hintText:
                          'Visible to the team only — design or copy instructions.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _driveCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Google Drive link',
                      hintText: 'https://drive.google.com/file/d/.../view',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(title: 'Schedule & workflow'),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _scheduledDate ?? DateTime.now(),
                              firstDate: DateTime(2024),
                              lastDate: DateTime(2035),
                            );
                            if (picked != null) {
                              setState(() => _scheduledDate = picked);
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Scheduled date',
                              suffixIcon:
                                  Icon(Icons.calendar_today_outlined, size: 16),
                            ),
                            child: Text(
                              _scheduledDate != null
                                  ? '${_scheduledDate!.year}-${_scheduledDate!.month.toString().padLeft(2, '0')}-${_scheduledDate!.day.toString().padLeft(2, '0')}'
                                  : 'mm/dd/yyyy',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showTimePicker(
                              context: context,
                              initialTime: _scheduledTime,
                            );
                            if (picked != null) {
                              setState(() => _scheduledTime = picked);
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Time',
                              suffixIcon: Icon(Icons.access_time, size: 16),
                            ),
                            child: Text(_scheduledTime.format(context)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _status,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: const [
                      DropdownMenuItem(
                        value: 'draft',
                        child: Text('Idea Draft'),
                      ),
                      DropdownMenuItem(
                        value: 'in_creation',
                        child: Text('In Creation'),
                      ),
                      DropdownMenuItem(
                        value: 'in_review',
                        child: Text('Pending Review'),
                      ),
                      DropdownMenuItem(
                        value: 'scheduled',
                        child: Text('Scheduled'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _status = v);
                    },
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _requireApproval,
                    onChanged: (v) =>
                        setState(() => _requireApproval = v ?? true),
                    title: const Text(
                      'Require approval before publishing',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: const Icon(Icons.check, size: 18),
                  label: Text(_saving ? 'Creating...' : 'Create post'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _ContentCalendarTab extends StatefulWidget {
  const _ContentCalendarTab({required this.posts});

  final List<ContentPostModel> posts;

  @override
  State<_ContentCalendarTab> createState() => _ContentCalendarTabState();
}

class _ContentCalendarTabState extends State<_ContentCalendarTab> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final firstDay = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final startOffset = firstDay.weekday % 7;
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(
                    () => _month = DateTime(_month.year, _month.month - 1),
                  ),
                ),
                OutlinedButton(
                  onPressed: () => setState(
                    () => _month = DateTime(now.year, now.month),
                  ),
                  child: const Text('Today'),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => setState(
                    () => _month = DateTime(_month.year, _month.month + 1),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${months[_month.month - 1]} ${_month.year}',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text('SUN', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                    Text('MON', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                    Text('TUE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                    Text('WED', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                    Text('THU', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                    Text('FRI', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                    Text('SAT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                  ],
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    childAspectRatio: 1,
                  ),
                  itemCount: startOffset + daysInMonth,
                  itemBuilder: (_, idx) {
                    if (idx < startOffset) return const SizedBox.shrink();
                    final day = idx - startOffset + 1;
                    final isToday = now.year == _month.year &&
                        now.month == _month.month &&
                        now.day == day;
                    return Center(
                      child: Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: isToday
                            ? const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              )
                            : null,
                        child: Text(
                          '$day',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                isToday ? FontWeight.w700 : FontWeight.w500,
                            color: isToday ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        if (widget.posts.isNotEmpty) ...[
          const SizedBox(height: 16),
          const SectionHeader(title: 'Posts'),
          const SizedBox(height: 8),
          ...widget.posts.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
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
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ContentDashboardTab extends StatelessWidget {
  const _ContentDashboardTab({required this.posts});

  final List<ContentPostModel> posts;

  @override
  Widget build(BuildContext context) {
    int countStatus(String s) =>
        posts.where((p) => p.status.toLowerCase() == s).length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 1.05,
          children: [
            KpiCard(
              label: 'PLANNED',
              value: '${countStatus('planned') + countStatus('draft')}',
              subtitle: 'Ideas & briefs',
            ),
            KpiCard(
              label: 'IN CREATION',
              value: '${countStatus('in_creation')}',
              subtitle: 'Copy & creatives',
            ),
            KpiCard(
              label: 'PENDING REVIEW',
              value: '${countStatus('in_review') + countStatus('pending_review')}',
              subtitle: 'Awaiting approval',
              valueColor: AppColors.warning,
            ),
            KpiCard(
              label: 'SCHEDULED',
              value: '${countStatus('scheduled')}',
              subtitle: 'Ready on calendar',
              valueColor: AppColors.purple,
            ),
            KpiCard(
              label: 'PUBLISHED',
              value: '${countStatus('published')}',
              subtitle: 'Live posts',
              valueColor: AppColors.success,
            ),
            KpiCard(
              label: 'MISSED / FAILED',
              value: '${countStatus('failed')}',
              subtitle: '0 overdue • 0 failed',
              valueColor: AppColors.danger,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(title: "Today's Posting Schedule"),
                const SizedBox(height: 8),
                Text(
                  'No posts scheduled for today.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(title: 'Content Pending Review'),
                const SizedBox(height: 8),
                Text(
                  'All caught up — nothing pending review.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ),
      ],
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
                    if (ref.watch(authProvider).user?.isMarketingManagerOrAdmin ==
                        true) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.success,
                              ),
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(adminRepositoryProvider)
                                      .reviewContent(
                                        postId,
                                        decision: 'approve',
                                      );
                                  ref.invalidate(
                                    staffContentDetailProvider(postId),
                                  );
                                  ref.invalidate(staffContentProvider);
                                  if (context.mounted) {
                                    showAppSnackBar(
                                      context,
                                      'Content approved.',
                                    );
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
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text('Approve'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(adminRepositoryProvider)
                                      .publishContent(postId);
                                  ref.invalidate(
                                    staffContentDetailProvider(postId),
                                  );
                                  ref.invalidate(staffContentProvider);
                                  if (context.mounted) {
                                    showAppSnackBar(
                                      context,
                                      'Content published.',
                                    );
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
                              icon: const Icon(Icons.publish, size: 18),
                              label: const Text('Publish'),
                            ),
                          ),
                        ],
                      ),
                    ],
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

