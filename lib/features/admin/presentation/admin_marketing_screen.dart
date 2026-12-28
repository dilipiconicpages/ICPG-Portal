import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/admin_repository.dart';

final _marketingDashboardProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(adminRepositoryProvider).getMarketingDashboard();
});

final _marketingCampaignsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(adminRepositoryProvider).getMarketingCampaigns();
});

final _marketingTemplatesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(adminRepositoryProvider).getMarketingTemplates();
});

final _marketingSuppressionsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(adminRepositoryProvider).getMarketingSuppressions();
});

class AdminMarketingScreen extends ConsumerStatefulWidget {
  const AdminMarketingScreen({super.key});

  @override
  ConsumerState<AdminMarketingScreen> createState() =>
      _AdminMarketingScreenState();
}

class _AdminMarketingScreenState extends ConsumerState<AdminMarketingScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Email Marketing'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Campaigns'),
            Tab(text: 'Templates'),
            Tab(text: 'Suppressions'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildOverviewTab(),
          _buildCampaignsTab(),
          _buildTemplatesTab(),
          _buildSuppressionsTab(),
        ],
      ),
    );
  }

  Widget _buildOverviewTab() {
    final asyncDash = ref.watch(_marketingDashboardProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(_marketingDashboardProvider),
      child: asyncDash.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(_marketingDashboardProvider),
        ),
        data: (data) {
          final sentToday = (data['sentToday'] as num?)?.toInt() ?? 0;
          final dailyCap = (data['dailyCap'] as num?)?.toInt() ?? 0;
          final sent7 = (data['sent7'] as num?)?.toInt() ?? 0;
          final failed7 = (data['failed7'] as num?)?.toInt() ?? 0;
          final queued = (data['queued'] as num?)?.toInt() ?? 0;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.5,
                children: [
                  _MetricCard(
                    label: 'Sent Today',
                    value: '$sentToday / $dailyCap',
                    color: AppColors.primary,
                  ),
                  _MetricCard(
                    label: 'Sent (7d)',
                    value: '$sent7',
                    color: AppColors.success,
                  ),
                  _MetricCard(
                    label: 'Failed (7d)',
                    value: '$failed7',
                    color: AppColors.danger,
                  ),
                  _MetricCard(
                    label: 'Queued',
                    value: '$queued',
                    color: AppColors.warning,
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCampaignsTab() {
    final asyncList = ref.watch(_marketingCampaignsProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(_marketingCampaignsProvider),
      child: asyncList.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(_marketingCampaignsProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateView(
              icon: Icons.mark_email_read_outlined,
              title: 'No email campaigns',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final c = items[index];
              final id = (c['id'] as num?)?.toInt() ?? 0;
              final name = (c['name'] ?? 'Campaign').toString();
              final status = (c['status'] ?? 'draft').toString();
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          StatusBadge(status: status),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (status == 'draft' || status == 'scheduled')
                            FilledButton.tonal(
                              onPressed: () => _runAction(id, 'send'),
                              child: const Text('Send Now'),
                            ),
                          if (status == 'sending')
                            OutlinedButton(
                              onPressed: () => _runAction(id, 'pause'),
                              child: const Text('Pause'),
                            ),
                          if (status == 'paused')
                            FilledButton.tonal(
                              onPressed: () => _runAction(id, 'resume'),
                              child: const Text('Resume'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _runAction(int id, String action) async {
    try {
      await ref
          .read(adminRepositoryProvider)
          .marketingCampaignAction(id, action);
      ref.invalidate(_marketingCampaignsProvider);
      if (mounted) showAppSnackBar(context, 'Campaign ${action}ed.');
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  Widget _buildTemplatesTab() {
    final asyncList = ref.watch(_marketingTemplatesProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(_marketingTemplatesProvider),
      child: asyncList.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(_marketingTemplatesProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateView(
              icon: Icons.article_outlined,
              title: 'No email templates',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final t = items[index];
              final name = (t['name'] ?? 'Template').toString();
              final subject = (t['subject'] ?? '').toString();
              final active = t['is_active'] != false;
              return Card(
                child: ListTile(
                  title: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: subject.isNotEmpty ? Text(subject) : null,
                  trailing: StatusBadge(
                    status: active ? 'active' : 'inactive',
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildSuppressionsTab() {
    final asyncList = ref.watch(_marketingSuppressionsProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(_marketingSuppressionsProvider),
      child: asyncList.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(_marketingSuppressionsProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateView(
              icon: Icons.block_outlined,
              title: 'No suppressed contacts',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final s = items[index];
              final id = (s['id'] as num?)?.toInt() ?? 0;
              final contact =
                  (s['email'] ?? s['phone'] ?? 'Contact').toString();
              final channel = (s['channel'] ?? 'email').toString();
              return Card(
                child: ListTile(
                  title: Text(
                    contact,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(channel.toUpperCase()),
                  trailing: IconButton(
                    tooltip: 'Allow contact again',
                    icon: const Icon(
                      Icons.delete_outline,
                      color: AppColors.danger,
                    ),
                    onPressed: () async {
                      try {
                        await ref
                            .read(adminRepositoryProvider)
                            .deleteMarketingSuppression(id);
                        ref.invalidate(_marketingSuppressionsProvider);
                        if (context.mounted) {
                          showAppSnackBar(context, 'Suppression removed.');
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

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

