import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_response.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../core/widgets/file_helpers.dart';
import '../../admin/domain/admin_models.dart';
import '../../auth/presentation/profile_screen.dart';
import '../../notifications/presentation/notifications_screen.dart';
import '../../staff/domain/staff_models.dart';
import '../data/client_repository.dart';
import '../domain/client_models.dart';

final clientOverviewProvider = FutureProvider<ClientOverviewData>((ref) {
  return ref.watch(clientRepositoryProvider).getOverview();
});

final clientProjectsProvider = FutureProvider<List<ProjectModel>>((ref) {
  return ref.watch(clientRepositoryProvider).getProjects();
});

final clientProjectDetailProvider =
    FutureProvider.family<ProjectModel, int>((ref, id) {
  return ref.watch(clientRepositoryProvider).getProject(id);
});

final clientInvoicesProvider = FutureProvider<List<InvoiceModel>>((ref) {
  return ref.watch(clientRepositoryProvider).getInvoices();
});

final clientInvoiceDetailProvider =
    FutureProvider.family<InvoiceModel, int>((ref, id) {
  return ref.watch(clientRepositoryProvider).getInvoice(id);
});

final clientContentProvider = FutureProvider<List<ContentPostModel>>((ref) {
  return ref.watch(clientRepositoryProvider).getContent();
});

final clientContentDetailProvider =
    FutureProvider.family<ContentPostModel, int>((ref, id) {
  return ref.watch(clientRepositoryProvider).getContentPost(id);
});

class ClientShellScreen extends ConsumerStatefulWidget {
  const ClientShellScreen({super.key});

  @override
  ConsumerState<ClientShellScreen> createState() => _ClientShellScreenState();
}

class _ClientShellScreenState extends ConsumerState<ClientShellScreen> {
  int _selectedIndex = 0;

  static const _titles = [
    'Overview',
    'Projects',
    'Invoices',
  ];

  static const _views = [
    _ClientOverviewTab(),
    _ClientProjectsTab(),
    _ClientInvoicesTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_selectedIndex]),
        actions: [
          const NotificationBellButton(),
          IconButton(
            tooltip: 'Company Profile',
            onPressed: () => context.push('/client/profile'),
            icon: const Icon(Icons.business_outlined),
          ),
          const ProfileAvatarButton(),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: _views,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (v) => setState(() => _selectedIndex = v),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: Icon(Icons.folder_outlined),
            selectedIcon: Icon(Icons.folder),
            label: 'Projects',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Invoices',
          ),
        ],
      ),
    );
  }
}

class _ClientOverviewTab extends ConsumerWidget {
  const _ClientOverviewTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncOverview = ref.watch(clientOverviewProvider);

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(clientOverviewProvider),
      child: asyncOverview.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(clientOverviewProvider),
        ),
        data: (overview) => ListView(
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
                          'Client Portal',
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    letterSpacing: -0.3,
                                  ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Track your projects, deliverables & invoices',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.82),
                                  ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.business_center_outlined,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (overview.kpis.isNotEmpty) ...[
              const SectionHeader(title: 'Account Overview'),
              const SizedBox(height: 10),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.3,
                ),
                itemCount: overview.kpis.length,
                itemBuilder: (context, idx) {
                  final kpi = overview.kpis[idx];
                  return KpiCard(
                    label: kpi.label,
                    value: kpi.value,
                    icon: Icons.insights_outlined,
                  );
                },
              ),
              const SizedBox(height: 20),
            ],
            const SectionHeader(title: 'Recent Project Updates'),
            const SizedBox(height: 8),
            if (overview.recentUpdates.isEmpty)
              const EmptyStateView(
                title: 'No recent updates',
                subtitle: 'Your project updates will appear here.',
                icon: Icons.timeline_outlined,
              )
            else
              ...overview.recentUpdates.map(
                (u) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      title: Text(
                        u.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${u.body}\n${formatDisplayDateTime(u.createdAt)}',
                      ),
                      isThreeLine: true,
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

class _ClientProjectsTab extends ConsumerWidget {
  const _ClientProjectsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncProjects = ref.watch(clientProjectsProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(clientProjectsProvider),
      child: asyncProjects.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(clientProjectsProvider),
        ),
        data: (projects) {
          if (projects.isEmpty) {
            return const EmptyStateView(
              title: 'No active projects',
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
                child: ListTile(
                  onTap: () => context.push('/client/projects/${p.id}'),
                  title: Text(
                    p.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${p.progress}% complete'
                    '${p.deadline != null ? ' • Due ${formatDisplayDate(p.deadline)}' : ''}',
                  ),
                  trailing: StatusBadge(status: p.status),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class ClientProjectDetailScreen extends ConsumerWidget {
  const ClientProjectDetailScreen({super.key, required this.projectId});

  final int projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncProject = ref.watch(clientProjectDetailProvider(projectId));

    return Scaffold(
      appBar: AppBar(title: const Text('Project Progress')),
      body: asyncProject.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(clientProjectDetailProvider(projectId)),
        ),
        data: (project) => ListView(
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
                    AnimatedProgressBar(progress: project.progress),
                    const SizedBox(height: 8),
                    InfoRow(
                      label: 'Progress',
                      value: '${project.progress}%',
                    ),
                    InfoRow(
                      label: 'Deadline',
                      value: formatDisplayDate(project.deadline),
                    ),
                    if (project.description != null) ...[
                      const Divider(height: 20),
                      Text(project.description!),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const SectionHeader(title: 'Timeline Updates'),
            const SizedBox(height: 8),
            if (project.updates.isEmpty)
              const EmptyStateView(
                title: 'No updates posted yet',
                icon: Icons.timeline_outlined,
              )
            else
              ...project.updates.map(
                (u) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      title: Text(
                        u.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${u.body}\n${formatDisplayDateTime(u.createdAt)}',
                      ),
                      isThreeLine: true,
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

class _ClientInvoicesTab extends ConsumerWidget {
  const _ClientInvoicesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncInvoices = ref.watch(clientInvoicesProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(clientInvoicesProvider),
      child: asyncInvoices.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(clientInvoicesProvider),
        ),
        data: (invoices) {
          if (invoices.isEmpty) {
            return const EmptyStateView(
              title: 'No invoices available',
              icon: Icons.receipt_long_outlined,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: invoices.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final inv = invoices[idx];
              return Card(
                child: ListTile(
                  onTap: () => context.push('/client/invoices/${inv.id}'),
                  title: Text(
                    inv.invoiceNumber,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${formatCurrency(inv.totalAmount)}'
                    '${inv.dueDate != null ? ' • Due ${formatDisplayDate(inv.dueDate)}' : ''}',
                  ),
                  trailing: StatusBadge(status: inv.status),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class ClientInvoiceDetailScreen extends ConsumerWidget {
  const ClientInvoiceDetailScreen({super.key, required this.invoiceId});

  final int invoiceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncInvoice = ref.watch(clientInvoiceDetailProvider(invoiceId));

    return Scaffold(
      appBar: AppBar(title: const Text('Invoice')),
      body: asyncInvoice.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(clientInvoiceDetailProvider(invoiceId)),
        ),
        data: (inv) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            inv.invoiceNumber,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        StatusBadge(status: inv.status),
                      ],
                    ),
                    const SizedBox(height: 12),
                    InfoRow(
                      label: 'Total',
                      value: formatCurrency(inv.totalAmount),
                    ),
                    InfoRow(
                      label: 'Paid',
                      value: formatCurrency(inv.paidAmount),
                    ),
                    InfoRow(
                      label: 'Due',
                      value: formatCurrency(inv.dueAmount),
                    ),
                    InfoRow(
                      label: 'Due Date',
                      value: formatDisplayDate(inv.dueDate),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => FileHelpers.downloadAndShare(
                        context,
                        apiClient: ref.read(apiClientProvider),
                        endpoint: ApiEndpoints.clientInvoicePdf(invoiceId),
                        fileName: 'invoice_${inv.invoiceNumber}.pdf',
                      ),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('Download & Share PDF'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClientContentTab extends ConsumerWidget {
  const _ClientContentTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncContent = ref.watch(clientContentProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(clientContentProvider),
      child: asyncContent.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(clientContentProvider),
        ),
        data: (posts) {
          if (posts.isEmpty) {
            return const EmptyStateView(
              title: 'No content scheduled',
              icon: Icons.calendar_month_outlined,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: posts.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final post = posts[idx];
              return Card(
                child: ListTile(
                  onTap: () => context.push('/client/content/${post.id}'),
                  title: Text(
                    post.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${post.platform ?? 'Social'} • ${formatDisplayDateTime(post.scheduledAt)}',
                  ),
                  trailing: StatusBadge(status: post.status),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class ClientContentDetailScreen extends ConsumerWidget {
  const ClientContentDetailScreen({super.key, required this.postId});

  final int postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncPost = ref.watch(clientContentDetailProvider(postId));

    return Scaffold(
      appBar: AppBar(title: const Text('Content Post')),
      body: asyncPost.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(clientContentDetailProvider(postId)),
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
                    InfoRow(
                      label: 'Scheduled',
                      value: formatDisplayDateTime(post.scheduledAt),
                    ),
                    if (post.caption != null) ...[
                      const Divider(height: 20),
                      Text(post.caption!),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const SectionHeader(title: 'Media Files'),
            const SizedBox(height: 8),
            if (post.media.isEmpty)
              const Text(
                'No media attachments.',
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
                      trailing: IconButton(
                        icon: const Icon(Icons.download_outlined),
                        onPressed: () => FileHelpers.downloadAndShare(
                          context,
                          apiClient: ref.read(apiClientProvider),
                          endpoint: ApiEndpoints.clientMediaDownload(m.id),
                          fileName: m.fileName,
                        ),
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

class ClientProfileScreen extends ConsumerStatefulWidget {
  const ClientProfileScreen({super.key});

  @override
  ConsumerState<ClientProfileScreen> createState() =>
      _ClientProfileScreenState();
}

class _ClientProfileScreenState extends ConsumerState<ClientProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _companyCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ref.read(clientRepositoryProvider).getOnboarding();
      if (!mounted) return;
      _companyCtrl.text = data.companyName;
      _phoneCtrl.text = data.phone;
      _websiteCtrl.text = data.website;
      _addressCtrl.text = data.address;
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _companyCtrl.dispose();
    _phoneCtrl.dispose();
    _websiteCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(clientRepositoryProvider).updateClientProfile(
            companyName: _companyCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
            website: _websiteCtrl.text.trim(),
            address: _addressCtrl.text.trim(),
          );
      if (mounted) showAppSnackBar(context, 'Company profile saved.');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.detailedMessage);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Company Profile')),
      body: _loading
          ? const LoadingView()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FormErrorBanner(message: _error),
                        TextFormField(
                          controller: _companyCtrl,
                          decoration:
                              const InputDecoration(labelText: 'Company Name'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Required'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _phoneCtrl,
                          decoration: const InputDecoration(labelText: 'Phone'),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _websiteCtrl,
                          decoration:
                              const InputDecoration(labelText: 'Website'),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _addressCtrl,
                          decoration:
                              const InputDecoration(labelText: 'Address'),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _saving ? null : _save,
                          child: _saving
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                )
                              : const Text('Save Profile'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

