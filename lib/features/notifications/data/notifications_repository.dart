import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_response.dart';
import '../domain/notification_model.dart';

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(apiClientProvider)),
);

class NotificationsRepository {
  NotificationsRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<PaginatedResponse<NotificationItem>> getNotifications({
    int page = 1,
  }) async {
    final data = await _apiClient.get(
      ApiEndpoints.notifications,
      queryParameters: {'page': page},
    );
    return PaginatedResponse.fromDynamic(
      data,
      NotificationItem.fromJson,
      preferredKeys: const ['notifications', 'items', 'data'],
    );
  }

  Future<int> getUnreadCount() async {
    final data = await _apiClient.get(ApiEndpoints.notificationsUnreadCount);
    final map = asMap(data);
    return asInt(
      map['unread_count'] ?? map['count'] ?? data,
      fallback: 0,
    );
  }

  Future<void> markAllRead() =>
      _apiClient.post(ApiEndpoints.notificationsReadAll);

  Future<void> markRead(String id) =>
      _apiClient.post(ApiEndpoints.notificationRead(id));

  Future<void> markUnread(String id) =>
      _apiClient.post(ApiEndpoints.notificationUnread(id));

  Future<void> deleteNotification(String id) =>
      _apiClient.delete(ApiEndpoints.notification(id));
}

