class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.errors = const {},
  });

  final int? statusCode;
  final String message;
  final String? code;
  final Map<String, List<String>> errors;

  bool get isUnauthorized => statusCode == 401;
  bool get isOnboardingRequired =>
      statusCode == 403 && code == 'ONBOARDING_REQUIRED';
  bool get isValidationError => statusCode == 422;

  String? errorFor(String field) {
    final list = errors[field];
    if (list == null || list.isEmpty) return null;
    return list.first;
  }

  String get detailedMessage {
    if (errors.isEmpty) return message;
    final trimmedMsg = message.trim();
    final unique = <String>[];
    for (final e in errors.values.expand((e) => e)) {
      final t = e.trim();
      if (t.isNotEmpty && t != trimmedMsg && !unique.contains(t)) {
        unique.add(t);
      }
    }
    if (unique.isEmpty) return message;
    return '$message\n${unique.join('\n')}';
  }

  @override
  String toString() =>
      'ApiException(statusCode: $statusCode, code: $code, message: $message)';
}

class ApiResponse<T> {
  const ApiResponse({
    required this.success,
    required this.data,
    required this.message,
  });

  final bool success;
  final T data;
  final String message;
}

class PaginationMeta {
  const PaginationMeta({
    this.currentPage = 1,
    this.lastPage = 1,
    this.perPage = 15,
    this.total = 0,
  });

  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;

  bool get hasMore => currentPage < lastPage;

  factory PaginationMeta.fromJson(Map<String, dynamic> json) {
    return PaginationMeta(
      currentPage: asInt(json['current_page'], fallback: 1),
      lastPage: asInt(json['last_page'], fallback: 1),
      perPage: asInt(json['per_page'], fallback: 15),
      total: asInt(json['total'], fallback: 0),
    );
  }
}

class PaginatedResponse<T> {
  const PaginatedResponse({
    required this.items,
    required this.meta,
  });

  final List<T> items;
  final PaginationMeta meta;

  factory PaginatedResponse.fromDynamic(
    dynamic raw,
    T Function(Map<String, dynamic> json) fromJson, {
    List<String> preferredKeys = const ['items', 'data', 'records', 'results'],
  }) {
    if (raw is List) {
      final items = raw
          .whereType<Map>()
          .map((e) => fromJson(Map<String, dynamic>.from(e)))
          .toList();
      return PaginatedResponse(
        items: items,
        meta: PaginationMeta(total: items.length),
      );
    }

    final map = asMap(raw);
    List<dynamic> list = const [];
    for (final key in preferredKeys) {
      final candidate = map[key];
      if (candidate is List) {
        list = candidate;
        break;
      }
    }
    if (list.isEmpty && map['data'] is Map) {
      final nested = asMap(map['data']);
      for (final key in preferredKeys) {
        final candidate = nested[key];
        if (candidate is List) {
          list = candidate;
          break;
        }
      }
    }

    final metaSource = map['meta'] is Map
        ? asMap(map['meta'])
        : map['pagination'] is Map
            ? asMap(map['pagination'])
            : map;

    final items = list
        .whereType<Map>()
        .map((e) => fromJson(Map<String, dynamic>.from(e)))
        .toList();

    return PaginatedResponse(
      items: items,
      meta: PaginationMeta.fromJson(metaSource),
    );
  }
}

Map<String, dynamic> asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const {};
}

List<dynamic> asList(dynamic value) {
  if (value is List) return value;
  return const [];
}

List<Map<String, dynamic>> asMapList(dynamic value) {
  return asList(value)
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

String asString(dynamic value, {String fallback = ''}) {
  if (value == null) return fallback;
  return value.toString();
}

String? asNullableString(dynamic value) {
  if (value == null) return null;
  final s = value.toString().trim();
  return s.isEmpty ? null : s;
}

int asInt(dynamic value, {int fallback = 0}) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ?? fallback;
}

int? asNullableInt(dynamic value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

double asDouble(dynamic value, {double fallback = 0}) {
  if (value == null) return fallback;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? fallback;
}

bool asBool(dynamic value, {bool fallback = false}) {
  if (value == null) return fallback;
  if (value is bool) return value;
  if (value is num) return value != 0;
  final s = value.toString().toLowerCase().trim();
  if (s == 'true' || s == '1' || s == 'yes') return true;
  if (s == 'false' || s == '0' || s == 'no') return false;
  return fallback;
}

List<Map<String, dynamic>> extractMapList(
  dynamic raw, {
  List<String> keys = const ['items', 'data', 'records', 'results'],
}) {
  if (raw is List) return asMapList(raw);
  final map = asMap(raw);
  for (final key in keys) {
    final candidate = map[key];
    if (candidate is List) {
      return asMapList(candidate);
    }
    if (candidate is Map) {
      final nested = asMap(candidate);
      if (nested['data'] is List) return asMapList(nested['data']);
      if (nested['items'] is List) return asMapList(nested['items']);
    }
  }
  return const [];
}

