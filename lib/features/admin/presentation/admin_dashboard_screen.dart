import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../auth/presentation/auth_provider.dart';
import '../../staff/domain/staff_models.dart';
import '../data/admin_repository.dart';

final adminDashboardProvider = FutureProvider<StaffDashboardData>((ref) {
  return ref.watch(adminRepositoryProvider).getDashboard();
});

final adminDashboardBreakdownProvider =
    FutureProvider<Map<String, dynamic>>((ref) {
  return ref.watch(adminRepositoryProvider).getDashboardBreakdown();
});

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final asyncDash = ref.watch(adminDashboardProvider);
    final asyncBreakdown = ref.watch(adminDashboardBreakdownProvider);
    final lookups = ref.watch(adminLookupsProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(adminDashboardProvider);
        ref.invalidate(adminDashboardBreakdownProvider);
        ref.invalidate(adminLookupsProvider);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppColors.heroGradient,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.22),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Executive Dashboard',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.3,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Signed in as ${user?.name ?? 'Admin'}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.82),
                            ),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => context.push('/staff/attendance'),
                  icon: const Icon(Icons.fingerprint, size: 18),
                  label: const Text('Attendance'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          lookups.maybeWhen(
            data: (lk) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Chip(label: Text('Customers: ${lk.customers.length}')),
                Chip(label: Text('Staff: ${lk.staff.length}')),
                Chip(label: Text('Projects: ${lk.projects.length}')),
                Chip(label: Text('Brands: ${lk.brands.length}')),
              ],
            ),
            orElse: () => const SizedBox.shrink(),
          ),
          const SizedBox(height: 16),
          asyncDash.when(
            loading: () => const SkeletonGridView(itemCount: 4),
            error: (e, _) => ErrorStateView(
              error: e,
              onRetry: () => ref.invalidate(adminDashboardProvider),
            ),
            data: (dash) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (dash.kpis.isNotEmpty) ...[
                  const SectionHeader(title: 'Key Metrics'),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.3,
                    ),
                    itemCount: dash.kpis.length,
                    itemBuilder: (context, idx) {
                      final kpi = dash.kpis[idx];
                      return KpiCard(
                        label: kpi.label,
                        value: kpi.value,
                        icon: Icons.analytics_outlined,
                      );
                    },
                  ),
                ],
                const SizedBox(height: 18),
                asyncBreakdown.maybeWhen(
                  data: (breakdown) {
                    final entries = breakdown.entries
                        .where((e) => e.value is num || e.value is String)
                        .toList();
                    if (entries.isEmpty) return const SizedBox.shrink();
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SectionHeader(title: 'Breakdown'),
                            const SizedBox(height: 8),
                            ...entries.map(
                              (e) => InfoRow(
                                label: e.key.replaceAll('_', ' '),
                                value: e.value.toString(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

