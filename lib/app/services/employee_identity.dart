import 'dart:io';

/// Who is using this workstation. Once an employee has signed in, [username]
/// is their CRM account name (used for greetings, presence and as the
/// default assignee); before that it is the Windows user name. The CRM never
/// trusts this value: ownership comes from the API token.
class EmployeeIdentity {
  EmployeeIdentity({String? username, String? deviceName})
    : _windowsUser = _clean(username ?? _detectUser()),
      deviceName = _clean(deviceName ?? _detectDevice());

  final String _windowsUser;
  final String deviceName;

  /// Set by the app binding to read the signed-in employee's name.
  String? Function()? signedInName;

  String get username {
    final name = signedInName?.call()?.trim();
    return (name == null || name.isEmpty) ? _windowsUser : name;
  }

  /// Stable id for the heartbeat (`user@computer`, max 50 characters).
  String get employeeId {
    final id = deviceName.isEmpty ? _windowsUser : '$_windowsUser@$deviceName';
    return id.length > 50 ? id.substring(0, 50) : id;
  }

  static String _clean(String value) => value.trim();

  static String _detectUser() {
    try {
      return Platform.environment['USERNAME'] ??
          Platform.environment['USER'] ??
          '';
    } catch (_) {
      return '';
    }
  }

  static String _detectDevice() {
    try {
      return Platform.environment['COMPUTERNAME'] ??
          Platform.environment['HOSTNAME'] ??
          '';
    } catch (_) {
      return '';
    }
  }
}
