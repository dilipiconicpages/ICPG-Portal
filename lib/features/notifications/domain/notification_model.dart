import '../../../core/network/api_response.dart';

class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.isRead,
    this.type,
    this.createdAt,
    this.data = const {},
  });

  final String id;
  final String title;
  final String body;
  final bool isRead;
  final String? type;
  final String? createdAt;
  final Map<String, dynamic> data;

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    final payload = asMap(json['data']);
    final readAt = asNullableString(json['read_at']);
    return NotificationItem(
      id: asString(json['id']),
      title: asString(
        json['title'] ?? payload['title'],
        fallback: 'Notification',
      ),
      body: asString(
        json['body'] ?? json['message'] ?? payload['body'] ?? payload['message'],
      ),
      isRead: json.containsKey('is_read')
          ? asBool(json['is_read'])
          : readAt != null,
      type: asNullableString(json['type'] ?? payload['type']),
      createdAt: asNullableString(json['created_at']),
      data: payload,
    );
  }

  NotificationItem copyWith({bool? isRead}) {
    return NotificationItem(
      id: id,
      title: title,
      body: body,
      isRead: isRead ?? this.isRead,
      type: type,
      createdAt: createdAt,
      data: data,
    );
  }
}

