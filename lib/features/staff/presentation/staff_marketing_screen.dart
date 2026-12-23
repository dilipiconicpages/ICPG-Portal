import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_response.dart';
import '../../../core/widgets/common_widgets.dart';

final staffMarketingDashboardProvider =
    FutureProvider<Map<String, dynamic>>((ref) async {
  final data = await ref
      .watch(apiClientProvider)
      .get(ApiEndpoints.staffMarketingDashboard);
  return asMap(data);
});

final staffWaCampaignsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final data =
      await ref.watch(apiClientProvider).get(ApiEndpoints.staffWaCampaigns);
  return extractMapList(
    data,
    keys: const ['campaigns', 'items', 'data'],
  );
});

final staffWaTemplatesProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final data =
      await ref.watch(apiClientProvider).get(ApiEndpoints.staffWaTemplates);
  return extractMapList(
    data,
    keys: const ['templates', 'items', 'data'],
  );
});

class StaffMarketingScreen extends ConsumerWidget {
  const StaffMarketingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Campaigns & Metrics'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Email KPIs'),
              Tab(text: 'WA Campaigns'),
              Tab(text: 'WA Templates'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _EmailMarketingTab(),
            _WaCampaignsTab(),
            _WaTemplatesTab(),
          ],
        ),
      ),
    );
  }
}

class _EmailMarketingTab extends ConsumerWidget {
  const _EmailMarketingTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncData = ref.watch(staffMarketingDashboardProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(staffMarketingDashboardProvider),
      child: asyncData.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffMarketingDashboardProvider),
        ),
        data: (data) {
          final entries = data.entries
              .where((e) => e.value is num || e.value is String)
              .toList();
          if (entries.isEmpty) {
            return const EmptyStateView(
              title: 'No email metrics yet',
              icon: Icons.mark_email_read_outlined,
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.3,
            ),
            itemCount: entries.length,
            itemBuilder: (context, idx) {
              final e = entries[idx];
              return KpiCard(
                label: e.key.replaceAll('_', ' ').toUpperCase(),
                value: e.value.toString(),
                icon: Icons.campaign_outlined,
              );
            },
          );
        },
      ),
    );
  }
}

class _WaCampaignsTab extends ConsumerWidget {
  const _WaCampaignsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncList = ref.watch(staffWaCampaignsProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(staffWaCampaignsProvider),
      child: asyncList.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffWaCampaignsProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateView(
              title: 'No WhatsApp campaigns',
              icon: Icons.campaign_outlined,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final item = items[idx];
              return Card(
                child: ListTile(
                  title: Text(
                    asString(item['name'] ?? item['title'], fallback: 'Campaign'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    'Sent: ${item['sent_count'] ?? item['sent'] ?? 0}',
                  ),
                  trailing: StatusBadge(
                    status: asString(item['status'], fallback: 'draft'),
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

class _WaTemplatesTab extends ConsumerWidget {
  const _WaTemplatesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncList = ref.watch(staffWaTemplatesProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(staffWaTemplatesProvider),
      child: asyncList.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffWaTemplatesProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateView(
              title: 'No WhatsApp templates',
              icon: Icons.description_outlined,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final item = items[idx];
              return Card(
                child: ListTile(
                  title: Text(
                    asString(item['name'] ?? item['title'], fallback: 'Template'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    asString(item['body'] ?? item['content'] ?? ''),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: StatusBadge(
                    status: asString(item['status'], fallback: 'approved'),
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

