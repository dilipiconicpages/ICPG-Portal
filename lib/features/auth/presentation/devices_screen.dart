import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/push_service.dart';
import '../../../core/widgets/common_widgets.dart';

final devicesListProvider = FutureProvider<List<RegisteredDevice>>((ref) {
  return ref.watch(pushServiceProvider).getDevices();
});

class DevicesScreen extends ConsumerWidget {
  const DevicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncDevices = ref.watch(devicesListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Registered Devices')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(devicesListProvider),
        child: asyncDevices.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorStateView(
            error: e,
            onRetry: () => ref.invalidate(devicesListProvider),
          ),
          data: (devices) {
            if (devices.isEmpty) {
              return const EmptyStateView(
                title: 'No registered devices',
                subtitle: 'Devices registered for push notifications appear here.',
                icon: Icons.devices_outlined,
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: devices.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final device = devices[index];
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.phone_android_outlined),
                    title: Text(device.deviceName ?? device.platform),
                    subtitle: Text(
                      '${device.platform.toUpperCase()} • v${device.appVersion ?? '-'}\n${formatDisplayDateTime(device.lastActiveAt)}',
                    ),
                    isThreeLine: true,
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final confirm = await showConfirmDialog(
                          context,
                          title: 'Remove Device',
                          message: 'Unregister this device from notifications?',
                          confirmLabel: 'Remove',
                          destructive: true,
                        );
                        if (!confirm || !context.mounted) return;
                        try {
                          await ref
                              .read(pushServiceProvider)
                              .deleteDevice(device.token);
                          ref.invalidate(devicesListProvider);
                        } catch (e) {
                          if (context.mounted) {
                            showAppSnackBar(context, e.toString(), isError: true);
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
      ),
    );
  }
}

