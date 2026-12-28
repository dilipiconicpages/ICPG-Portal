import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/admin_repository.dart';

final _adminRecurringInvoicesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(adminRepositoryProvider).getRecurringInvoices();
});

class AdminRecurringInvoicesScreen extends ConsumerWidget {
  const AdminRecurringInvoicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncList = ref.watch(_adminRecurringInvoicesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Recurring Invoices')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(_adminRecurringInvoicesProvider),
        child: asyncList.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(_adminRecurringInvoicesProvider),
          ),
          data: (items) {
            if (items.isEmpty) {
              return const EmptyStateView(
                icon: Icons.repeat_outlined,
                title: 'No recurring invoices',
                subtitle: 'Recurring invoice templates will appear here.',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = items[index];
                final id = (item['id'] as num?)?.toInt() ?? 0;
                final name = (item['name'] ?? 'Recurring Invoice').toString();
                final freq = (item['frequency'] ?? 'monthly').toString();
                final isActive = item['is_active'] != false &&
                    item['status']?.toString() != 'paused';
                final customer = item['customer'] is Map
                    ? (item['customer']['name'] ?? '').toString()
                    : (item['customer_name'] ?? '').toString();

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
                            StatusBadge(status: isActive ? 'active' : 'paused'),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          [
                            if (customer.isNotEmpty) customer,
                            freq.toUpperCase(),
                          ].join(' • '),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(adminRepositoryProvider)
                                      .generateRecurringInvoice(id);
                                  if (context.mounted) {
                                    showAppSnackBar(
                                      context,
                                      'Invoice generated.',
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
                              icon: const Icon(Icons.bolt, size: 16),
                              label: const Text('Generate Now'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(adminRepositoryProvider)
                                      .toggleRecurringInvoice(id);
                                  ref.invalidate(
                                    _adminRecurringInvoicesProvider,
                                  );
                                  if (context.mounted) {
                                    showAppSnackBar(
                                      context,
                                      isActive ? 'Paused.' : 'Resumed.',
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
                              icon: Icon(
                                isActive ? Icons.pause : Icons.play_arrow,
                                size: 16,
                              ),
                              label: Text(isActive ? 'Pause' : 'Resume'),
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              icon: const Icon(
                                Icons.delete_outline,
                                color: AppColors.danger,
                              ),
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(adminRepositoryProvider)
                                      .deleteRecurringInvoice(id);
                                  ref.invalidate(
                                    _adminRecurringInvoicesProvider,
                                  );
                                  if (context.mounted) {
                                    showAppSnackBar(
                                      context,
                                      'Recurring invoice deleted.',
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
      ),
    );
  }
}

Future<void> showSendInvoiceWhatsappSheet(
  BuildContext context,
  WidgetRef ref,
  int invoiceId,
) async {
  final phoneCtrl = TextEditingController();
  final captionCtrl = TextEditingController();
  bool sending = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Send Invoice on WhatsApp',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone (optional, uses customer phone if empty)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: captionCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Caption (optional)',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: sending
                  ? null
                  : () async {
                      setState(() => sending = true);
                      try {
                        await ref
                            .read(adminRepositoryProvider)
                            .sendInvoiceWhatsapp(
                              invoiceId,
                              phone: phoneCtrl.text.trim(),
                              caption: captionCtrl.text.trim(),
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          showAppSnackBar(
                            context,
                            'Invoice queued on WhatsApp.',
                          );
                        }
                      } catch (e) {
                        setState(() => sending = false);
                        if (context.mounted) {
                          showAppSnackBar(
                            context,
                            e.toString(),
                            isError: true,
                          );
                        }
                      }
                    },
              icon: const Icon(Icons.send),
              label: Text(sending ? 'Sending...' : 'Send on WhatsApp'),
            ),
          ],
        ),
      ),
    ),
  );

  Future.delayed(const Duration(milliseconds: 300), () {
    phoneCtrl.dispose();
    captionCtrl.dispose();
  });
}

