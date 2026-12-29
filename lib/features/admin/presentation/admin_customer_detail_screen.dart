import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';
import 'admin_finance_screen.dart';
import 'admin_operations_screen.dart';

final _adminCustomerDetailProvider =
    FutureProvider.autoDispose.family<CustomerModel, int>((ref, id) {
  return ref.watch(adminRepositoryProvider).getCustomer(id);
});

class AdminCustomerDetailScreen extends ConsumerStatefulWidget {
  const AdminCustomerDetailScreen({super.key, required this.customerId});

  final int customerId;

  @override
  ConsumerState<AdminCustomerDetailScreen> createState() =>
      _AdminCustomerDetailScreenState();
}

class _AdminCustomerDetailScreenState
    extends ConsumerState<AdminCustomerDetailScreen> {
  bool _runningOnly = true;

  @override
  Widget build(BuildContext context) {
    final asyncCustomer =
        ref.watch(_adminCustomerDetailProvider(widget.customerId));
    final allProjects =
        ref.watch(adminProjectsProvider).asData?.value ?? const [];
    final allInvoices =
        ref.watch(adminInvoicesProvider).asData?.value ?? const [];

    return Scaffold(
      appBar: AppBar(title: const Text('Client Detail')),
      body: RefreshIndicator(
        onRefresh: () async =>
            ref.invalidate(_adminCustomerDetailProvider(widget.customerId)),
        child: asyncCustomer.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () =>
                ref.invalidate(_adminCustomerDetailProvider(widget.customerId)),
          ),
          data: (c) {
            final displayName = c.companyName ?? c.name;
            final initials = displayName
                .trim()
                .split(' ')
                .where((w) => w.isNotEmpty)
                .take(2)
                .map((w) => w[0].toUpperCase())
                .join();

            final clientInvoices = allInvoices
                .where((i) => i.customerId == c.id)
                .toList();
            final totalValue = clientInvoices.fold<double>(
              0,
              (s, i) => s + i.totalAmount,
            );
            final paidValue = clientInvoices.fold<double>(
              0,
              (s, i) => s + i.paidAmount,
            );
            final pendingValue =
                (totalValue - paidValue).clamp(0.0, double.infinity).toDouble();
            final paidPct =
                totalValue > 0 ? (paidValue / totalValue).clamp(0.0, 1.0) : 0.0;

            final clientProjects = allProjects
                .where(
                  (p) =>
                      (p.customerName ?? '').trim().toLowerCase() ==
                      displayName.trim().toLowerCase(),
                )
                .toList();
            final runningProjects = clientProjects
                .where(
                  (p) =>
                      p.status.toLowerCase() != 'completed' &&
                      p.status.toLowerCase() != 'archived',
                )
                .toList();
            final visibleProjects =
                _runningOnly ? runningProjects : clientProjects;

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
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                initials.isEmpty ? 'C' : initials,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          displayName,
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const StatusBadge(status: 'active'),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Contact: ${c.name} • Admin',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: () {
                                if (clientInvoices.isNotEmpty) {
                                  context.push(
                                    '/admin/invoices/${clientInvoices.first.id}',
                                  );
                                } else {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const AdminFinanceScreen(),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.check, size: 16),
                              label: const Text('Mark as Paid'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      const AdminOperationsScreen(),
                                ),
                              ),
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text('New project'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.75,
                          children: [
                            _StatTile(
                              label: 'TOTAL VALUE',
                              value: formatCurrency(totalValue),
                              sub: '${clientProjects.length} project(s)',
                              color: AppColors.textPrimary,
                            ),
                            _StatTile(
                              label: 'PAYMENT BOOKED',
                              value: formatCurrency(paidValue),
                              sub: '${clientInvoices.length} invoice(s)',
                              color: AppColors.success,
                            ),
                            _StatTile(
                              label: 'PENDING',
                              value: formatCurrency(pendingValue),
                              sub: 'Still to collect',
                              color: AppColors.warning,
                            ),
                            const _StatTile(
                              label: 'IN MRR',
                              value: '₹0',
                              sub: 'Monthly retainer',
                              color: AppColors.textPrimary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: paidPct,
                            minHeight: 6,
                            backgroundColor: AppColors.surfaceMuted,
                            valueColor: const AlwaysStoppedAnimation(
                              AppColors.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ChoiceChip(
                              label: Text(
                                'Running projects ${runningProjects.length}',
                              ),
                              selected: _runningOnly,
                              onSelected: (_) =>
                                  setState(() => _runningOnly = true),
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: Text(
                                'All projects ${clientProjects.length}',
                              ),
                              selected: !_runningOnly,
                              onSelected: (_) =>
                                  setState(() => _runningOnly = false),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (visibleProjects.isEmpty)
                          const Text(
                            'No projects for this client.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          )
                        else
                          ...visibleProjects.map(
                            (p) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              onTap: () =>
                                  context.push('/admin/projects/${p.id}'),
                              title: Text(
                                p.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text('${p.progress}% work done'),
                              trailing: StatusBadge(status: p.status),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Contacts',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor:
                                  AppColors.primary.withValues(alpha: 0.12),
                              child: Text(
                                c.name.isNotEmpty
                                    ? c.name[0].toUpperCase()
                                    : 'C',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        c.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const StatusBadge(status: 'primary'),
                                    ],
                                  ),
                                  if ((c.phone ?? '').isNotEmpty)
                                    Text(
                                      c.phone!,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  if ((c.email ?? '').isNotEmpty)
                                    Text(
                                      c.email!,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Payment book',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (clientInvoices.isEmpty)
                          const Text(
                            'No invoices recorded for this client yet.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          )
                        else
                          ...clientInvoices.map(
                            (inv) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              onTap: () =>
                                  context.push('/admin/invoices/${inv.id}'),
                              title: Text(
                                inv.invoiceNumber,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                'Total: ${formatCurrency(inv.totalAmount)} • Paid: ${formatCurrency(inv.paidAmount)}',
                              ),
                              trailing: StatusBadge(status: inv.status),
                            ),
                          ),
                      ],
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

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  final String label;
  final String value;
  final String sub;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            sub,
            style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

