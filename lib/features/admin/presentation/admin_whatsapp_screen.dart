import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../data/admin_repository.dart';

final _waStatusProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.watch(adminRepositoryProvider).getWaStatus();
});

final _waConversationsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, q) {
  return ref
      .watch(adminRepositoryProvider)
      .getWaConversations(q: q.isEmpty ? null : q);
});

final _waCampaignsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(adminRepositoryProvider).getWaCampaigns();
});

final _waTemplatesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) {
  return ref.watch(adminRepositoryProvider).getWaTemplates();
});

final _waThreadProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, int>((ref, id) {
  return ref.watch(adminRepositoryProvider).getWaConversation(id);
});

class AdminWhatsAppScreen extends ConsumerStatefulWidget {
  const AdminWhatsAppScreen({super.key});

  @override
  ConsumerState<AdminWhatsAppScreen> createState() =>
      _AdminWhatsAppScreenState();
}

class _AdminWhatsAppScreenState extends ConsumerState<AdminWhatsAppScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WhatsApp'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Inbox'),
            Tab(text: 'Campaigns'),
            Tab(text: 'Templates'),
            Tab(text: 'Status'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildInboxTab(),
          _buildCampaignsTab(),
          _buildTemplatesTab(),
          _buildConnectionTab(),
        ],
      ),
    );
  }

  Widget _buildInboxTab() {
    final asyncList = ref.watch(_waConversationsProvider(_query));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v.trim()),
            decoration: const InputDecoration(
              hintText: 'Search conversations...',
              prefixIcon: Icon(Icons.search, size: 18),
              isDense: true,
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(_waConversationsProvider(_query)),
            child: asyncList.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorStateView(
                error: e,
                onRetry: () =>
                    ref.invalidate(_waConversationsProvider(_query)),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.chat_bubble_outline,
                    title: 'No conversations',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final c = items[index];
                    final id = (c['id'] as num?)?.toInt() ?? 0;
                    final title = (c['contact_name'] ??
                            c['name'] ??
                            c['phone'] ??
                            'Chat #$id')
                        .toString();
                    final rawLast = c['last_message'];
                    final lastMsg = rawLast is Map
                        ? (rawLast['body'] ?? rawLast['text'] ?? '').toString()
                        : (rawLast ?? '').toString();
                    final status = (c['status'] ?? 'open').toString();
                    final unread = (c['unread_count'] as num?)?.toInt() ?? 0;
                    final initials = title
                        .trim()
                        .split(' ')
                        .where((w) => w.isNotEmpty)
                        .take(2)
                        .map((w) => w[0].toUpperCase())
                        .join();

                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.primary.withValues(
                            alpha: 0.12,
                          ),
                          child: Text(
                            initials.isEmpty ? 'W' : initials,
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        title: Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          lastMsg.isNotEmpty ? lastMsg : status.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: unread > 0
                            ? CircleAvatar(
                                radius: 11,
                                backgroundColor: AppColors.primary,
                                child: Text(
                                  '$unread',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            : StatusBadge(status: status),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => AdminWaChatScreen(
                              conversationId: id,
                              title: title,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCampaignsTab() {
    final asyncList = ref.watch(_waCampaignsProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(_waCampaignsProvider),
      child: asyncList.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(_waCampaignsProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateView(
              icon: Icons.campaign_outlined,
              title: 'No WhatsApp campaigns',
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
                              onPressed: () =>
                                  _runCampaignAction(id, 'start'),
                              child: const Text('Start'),
                            ),
                          if (status == 'running')
                            OutlinedButton(
                              onPressed: () =>
                                  _runCampaignAction(id, 'pause'),
                              child: const Text('Pause'),
                            ),
                          if (status == 'paused')
                            FilledButton.tonal(
                              onPressed: () =>
                                  _runCampaignAction(id, 'resume'),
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

  Future<void> _runCampaignAction(int id, String action) async {
    try {
      await ref.read(adminRepositoryProvider).waCampaignAction(id, action);
      ref.invalidate(_waCampaignsProvider);
      if (mounted) showAppSnackBar(context, 'Campaign ${action}ed.');
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    }
  }

  Widget _buildTemplatesTab() {
    final asyncList = ref.watch(_waTemplatesProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(_waTemplatesProvider),
      child: asyncList.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(_waTemplatesProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateView(
              icon: Icons.description_outlined,
              title: 'No WhatsApp templates',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final t = items[index];
              final name = (t['name'] ?? 'Template').toString();
              final body = (t['body'] ?? '').toString();
              final category = (t['category'] ?? 'general').toString();
              return Card(
                child: ListTile(
                  title: Text(
                    name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: StatusBadge(status: category),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildConnectionTab() {
    final statusAsync = ref.watch(_waStatusProvider);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(_waStatusProvider),
      child: statusAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorStateView(
          error: e,
          onRetry: () => ref.invalidate(_waStatusProvider),
        ),
        data: (data) {
          final connected = data['connected'] == true;
          final stateLabel =
              (data['state_label'] ?? data['state'] ?? 'Unknown').toString();
          final phone = (data['phone'] ?? '—').toString();
          final sent = (data['daily_sent'] as num?)?.toInt() ?? 0;
          final cap = (data['daily_cap'] as num?)?.toInt() ?? 0;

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
                          const Text(
                            'WhatsApp Status',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          StatusBadge(
                            status: connected ? 'active' : 'offline',
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text('State: $stateLabel'),
                      Text('Phone: $phone'),
                      Text('Daily Quota: $sent / $cap'),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: () async {
                              try {
                                await ref
                                    .read(adminRepositoryProvider)
                                    .reconnectWa('office');
                                ref.invalidate(_waStatusProvider);
                                if (mounted) {
                                  showAppSnackBar(
                                    context,
                                    'Reconnect initiated.',
                                  );
                                }
                              } catch (e) {
                                if (mounted) {
                                  showAppSnackBar(
                                    context,
                                    e.toString(),
                                    isError: true,
                                  );
                                }
                              }
                            },
                            icon: const Icon(Icons.refresh),
                            label: const Text('Reconnect Office'),
                          ),
                          if (connected)
                            OutlinedButton(
                              onPressed: () async {
                                try {
                                  await ref
                                      .read(adminRepositoryProvider)
                                      .logoutWa('office');
                                  ref.invalidate(_waStatusProvider);
                                } catch (e) {
                                  if (mounted) {
                                    showAppSnackBar(
                                      context,
                                      e.toString(),
                                      isError: true,
                                    );
                                  }
                                }
                              },
                              child: const Text('Logout'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class AdminWaChatScreen extends ConsumerStatefulWidget {
  const AdminWaChatScreen({
    super.key,
    required this.conversationId,
    required this.title,
  });

  final int conversationId;
  final String title;

  @override
  ConsumerState<AdminWaChatScreen> createState() => _AdminWaChatScreenState();
}

class _AdminWaChatScreenState extends ConsumerState<AdminWaChatScreen> {
  final _msgCtrl = TextEditingController();
  bool _sending = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) ref.invalidate(_waThreadProvider(widget.conversationId));
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(adminRepositoryProvider)
          .sendWaMessage(widget.conversationId, text);
      _msgCtrl.clear();
      ref.invalidate(_waThreadProvider(widget.conversationId));
    } catch (e) {
      if (mounted) showAppSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final threadAsync = ref.watch(_waThreadProvider(widget.conversationId));

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.invalidate(_waThreadProvider(widget.conversationId)),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: threadAsync.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorStateView(
                error: e,
                onRetry: () =>
                    ref.invalidate(_waThreadProvider(widget.conversationId)),
              ),
              data: (data) {
                final messages = (data['messages'] as List?)
                        ?.whereType<Map>()
                        .map((e) => Map<String, dynamic>.from(e))
                        .toList() ??
                    const <Map<String, dynamic>>[];
                if (messages.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.chat_outlined,
                    title: 'No messages yet',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final m = messages[index];
                    final isOut = m['direction'] == 'out';
                    final body = (m['body'] ?? '').toString();
                    final status = (m['status'] ?? '').toString();
                    final at = (m['at'] ?? '').toString();
                    final timeStr =
                        at.isNotEmpty ? formatDisplayDateTime(at) : '';
                    final sLower = status.toLowerCase();
                    IconData? tickIcon;
                    Color tickColor = AppColors.textMuted;
                    if (isOut) {
                      if (sLower == 'queued') {
                        tickIcon = Icons.schedule;
                      } else if (sLower == 'sent') {
                        tickIcon = Icons.done;
                      } else if (sLower == 'delivered') {
                        tickIcon = Icons.done_all;
                      } else if (sLower == 'read') {
                        tickIcon = Icons.done_all;
                        tickColor = const Color(0xFF4F46E5);
                      } else if (sLower == 'failed') {
                        tickIcon = Icons.error_outline;
                        tickColor = AppColors.danger;
                      }
                    }
                    return Align(
                      alignment:
                          isOut ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.78,
                        ),
                        decoration: BoxDecoration(
                          color: isOut
                              ? const Color(0xFFE0E7FF)
                              : Colors.white,
                          border: Border.all(
                            color: isOut
                                ? const Color(0xFFC7D2FE)
                                : AppColors.border,
                          ),
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(14),
                            topRight: const Radius.circular(14),
                            bottomLeft: Radius.circular(isOut ? 14 : 4),
                            bottomRight: Radius.circular(isOut ? 4 : 14),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: isOut
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          children: [
                            Text(
                              body,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                              ),
                            ),
                            if (timeStr.isNotEmpty || tickIcon != null) ...[
                              const SizedBox(height: 3),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (timeStr.isNotEmpty)
                                    Text(
                                      timeStr,
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  if (tickIcon != null) ...[
                                    if (timeStr.isNotEmpty)
                                      const SizedBox(width: 4),
                                    Icon(
                                      tickIcon,
                                      size: 14,
                                      color: tickColor,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Type a message...',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

