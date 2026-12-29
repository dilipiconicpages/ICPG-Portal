import '../../../core/network/api_response.dart';

class AppMeta {
  const AppMeta({
    required this.name,
    required this.version,
    required this.roles,
    this.serverTime,
  });

  final String name;
  final String version;
  final List<String> roles;
  final String? serverTime;

  factory AppMeta.fromJson(Map<String, dynamic> json) {
    final rawRoles = asList(json['roles']).map((e) => e.toString()).toList();
    return AppMeta(
      name: asString(json['name'], fallback: 'ICPG Portal'),
      version: asString(json['version'], fallback: 'v1'),
      roles: rawRoles.isEmpty ? const ['admin', 'staff', 'client'] : rawRoles,
      serverTime: asNullableString(json['server_time']),
    );
  }
}

class GoogleAuthAvailability {
  const GoogleAuthAvailability({
    required this.available,
    this.url,
  });

  final bool available;
  final String? url;

  factory GoogleAuthAvailability.fromJson(Map<String, dynamic> json) {
    return GoogleAuthAvailability(
      available: asBool(json['available']),
      url: asNullableString(json['url']),
    );
  }
}

class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.avatar,
    this.designation,
    this.department,
    this.permissions = const [],
    this.isManager = false,
    this.isSales = false,
    this.isHr = false,
    this.onboardingComplete = true,
    this.raw = const {},
  });

  final int id;
  final String name;
  final String email;
  final String role;
  final String? phone;
  final String? avatar;
  final String? designation;
  final String? department;
  final List<String> permissions;
  final bool isManager;
  final bool isSales;
  final bool isHr;
  final bool onboardingComplete;
  final Map<String, dynamic> raw;

  bool get isAdmin => role == 'admin';
  bool get isStaff => role == 'staff';
  bool get isClient => role == 'client';

  bool get isMarketingDepartment =>
      (department ?? '').toLowerCase().contains('marketing');
  bool get isDevelopmentDepartment =>
      (department ?? '').toLowerCase().contains('develop');
  bool get isSalesDepartment =>
      (department ?? '').toLowerCase().contains('sales');
  bool get canAccessMarketing => isAdmin || isMarketingDepartment;
  bool get canAccessSales =>
      isAdmin || isSalesDepartment || (isSales && !isDevelopmentDepartment);
  bool get isMarketingManagerOrAdmin =>
      isAdmin || (isMarketingDepartment && isManager);

  bool can(String permission) {
    if (isAdmin) return true;
    return permissions.contains('*') || permissions.contains(permission);
  }

  bool canAny(List<String> perms) => perms.any(can);

  UserModel copyWith({
    String? name,
    String? email,
    String? phone,
    String? avatar,
    bool? onboardingComplete,
  }) {
    return UserModel(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role,
      phone: phone ?? this.phone,
      avatar: avatar ?? this.avatar,
      designation: designation,
      department: department,
      permissions: permissions,
      isManager: isManager,
      isSales: isSales,
      isHr: isHr,
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      raw: raw,
    );
  }

  factory UserModel.fromJson(
    Map<String, dynamic> json, {
    String? roleOverride,
    bool? onboardingOverride,
  }) {
    final userMap = json['user'] is Map ? asMap(json['user']) : json;
    final perms = asList(userMap['permissions'] ?? json['permissions'])
        .map((e) => e.toString())
        .toList();

    final resolvedRole = roleOverride ??
        asNullableString(json['role']) ??
        asNullableString(userMap['role']) ??
        'staff';

    final resolvedOnboarding = onboardingOverride ??
        asBool(
          json['onboarding_complete'] ?? userMap['onboarding_complete'],
          fallback: resolvedRole != 'client',
        );

    return UserModel(
      id: asInt(userMap['id']),
      name: asString(userMap['name'], fallback: 'User'),
      email: asString(userMap['email']),
      role: resolvedRole.toLowerCase(),
      phone: asNullableString(userMap['phone']),
      avatar: asNullableString(
        userMap['avatar'] ?? userMap['avatar_url'] ?? userMap['photo'],
      ),
      designation: asNullableString(userMap['designation']),
      department: asNullableString(userMap['department']),
      permissions: perms,
      isManager: asBool(userMap['is_manager'] ?? json['is_manager']) ||
          resolvedRole.toLowerCase() == 'manager' ||
          (asNullableString(userMap['designation']) ?? '')
              .toLowerCase()
              .contains('manager') ||
          perms.any(
            (p) =>
                p == 'team.view' ||
                p == 'leaves.approve' ||
                p == 'projects.create' ||
                p == 'projects.manage',
          ),
      isSales: asBool(userMap['is_sales'] ?? json['is_sales']),
      isHr: asBool(userMap['is_hr'] ?? json['is_hr']),
      onboardingComplete: resolvedOnboarding,
      raw: userMap,
    );
  }

  Map<String, dynamic> toCacheJson() {
    return {
      ...raw,
      'id': id,
      'name': name,
      'email': email,
      'role': role,
      'phone': phone,
      'avatar': avatar,
      'designation': designation,
      'department': department,
      'permissions': permissions,
      'is_manager': isManager,
      'is_sales': isSales,
      'is_hr': isHr,
      'onboarding_complete': onboardingComplete,
    };
  }
}

class LoginResult {
  const LoginResult({
    required this.token,
    required this.role,
    required this.onboardingComplete,
    required this.user,
  });

  final String token;
  final String role;
  final bool onboardingComplete;
  final UserModel user;

  factory LoginResult.fromJson(Map<String, dynamic> json) {
    final role = asString(json['role'], fallback: 'staff').toLowerCase();
    final onboarding = asBool(
      json['onboarding_complete'],
      fallback: role != 'client',
    );
    return LoginResult(
      token: asString(json['token']),
      role: role,
      onboardingComplete: onboarding,
      user: UserModel.fromJson(
        json,
        roleOverride: role,
        onboardingOverride: onboarding,
      ),
    );
  }
}

