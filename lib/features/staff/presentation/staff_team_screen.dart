import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/staff_repository.dart';
import '../domain/staff_models.dart';

final staffTeamProvider = FutureProvider<List<TeamMemberModel>>((ref) {
  return ref.watch(staffRepositoryProvider).getTeam();
});

final staffTeamMemberProvider =
    FutureProvider.family<TeamMemberModel, int>((ref, id) {
  return ref.watch(staffRepositoryProvider).getTeamMember(id);
});

class StaffTeamScreen extends ConsumerWidget {
  const StaffTeamScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncTeam = ref.watch(staffTeamProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Team Roster')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(staffTeamProvider),
        child: asyncTeam.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(staffTeamProvider),
          ),
          data: (members) {
            if (members.isEmpty) {
              return const EmptyStateView(
                title: 'No team members found',
                icon: Icons.groups_outlined,
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: members.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final m = members[idx];
                return Card(
                  child: ListTile(
                    onTap: () => context.push('/staff/team/${m.id}'),
                    leading: CircleAvatar(
                      backgroundColor:
                          AppColors.primary.withValues(alpha: 0.12),
                      backgroundImage: (m.avatar != null &&
                              m.avatar!.isNotEmpty)
                          ? CachedNetworkImageProvider(Env.resolveUrl(m.avatar))
                          : null,
                      child: (m.avatar != null && m.avatar!.isNotEmpty)
                          ? null
                          : Text(
                              m.name.isNotEmpty ? m.name[0].toUpperCase() : 'S',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                    ),
                    title: Text(
                      m.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      [
                        if (m.designation != null && m.designation!.isNotEmpty)
                          _titleCase(m.designation!),
                        if (m.department != null && m.department!.isNotEmpty)
                          _titleCase(m.department!),
                        if (m.email.isNotEmpty) m.email,
                      ].join(' • '),
                    ),
                    trailing: m.status != null
                        ? StatusBadge(status: m.status!)
                        : const Icon(Icons.chevron_right),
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

class StaffTeamMemberDetailScreen extends ConsumerWidget {
  const StaffTeamMemberDetailScreen({super.key, required this.userId});

  final int userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncMember = ref.watch(staffTeamMemberProvider(userId));

    return Scaffold(
      appBar: AppBar(title: const Text('Member Detail')),
      body: asyncMember.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(staffTeamMemberProvider(userId)),
        ),
        data: (member) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.name,
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    InfoRow(label: 'Email', value: member.email),
                    InfoRow(label: 'Phone', value: member.phone ?? '—'),
                    InfoRow(
                      label: 'Designation',
                      value: member.designation != null &&
                              member.designation!.isNotEmpty
                          ? _titleCase(member.designation!)
                          : '—',
                    ),
                    InfoRow(
                      label: 'Department',
                      value: member.department != null &&
                              member.department!.isNotEmpty
                          ? _titleCase(member.department!)
                          : '—',
                    ),
                    InfoRow(label: 'Status', value: member.status ?? 'Active'),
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

String _titleCase(String value) {
  return value
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1))
      .join(' ');
}

