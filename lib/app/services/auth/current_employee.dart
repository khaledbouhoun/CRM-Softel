/// The signed-in employee, as returned by `GET /auth/me` and the sign-in
/// endpoints. Permissions are only used to hide actions in the UI: the CRM
/// enforces every one of them on the server.
class CurrentEmployee {
  const CurrentEmployee({
    required this.id,
    required this.name,
    required this.role,
    this.email,
    this.jobTitle,
    this.permissions = const [],
  });

  factory CurrentEmployee.fromJson(Map<String, dynamic> json) =>
      CurrentEmployee(
        id: (json['id'] as num).toInt(),
        name: (json['name'] ?? '').toString(),
        role: (json['role'] ?? 'employee').toString(),
        email: json['email']?.toString(),
        jobTitle: json['job_title']?.toString(),
        permissions: [
          for (final p in (json['permissions'] as List? ?? const []))
            p.toString(),
        ],
      );

  final int id;
  final String name;
  final String role;
  final String? email;
  final String? jobTitle;
  final List<String> permissions;

  bool can(String permission) => permissions.contains(permission);

  bool get isAdmin => role == 'admin';

  bool get canViewAll => can('records.view_all');

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }
}

/// A colleague, for employee filters and assignment pickers.
class EmployeeOption {
  const EmployeeOption({
    required this.id,
    required this.name,
    required this.role,
  });

  factory EmployeeOption.fromJson(Map<String, dynamic> json) => EmployeeOption(
    id: (json['id'] as num).toInt(),
    name: (json['name'] ?? '').toString(),
    role: (json['role'] ?? 'employee').toString(),
  );

  final int id;
  final String name;
  final String role;
}
