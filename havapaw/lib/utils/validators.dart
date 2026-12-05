import 'package:easy_localization/easy_localization.dart';

/// Form validators shared by every screen, so the same field gets the same
/// rule and the same translated message everywhere in the app.
///
/// Each method returns null when the value is valid, or the error message.
class Validators {
  Validators._();

  static final RegExp _email = RegExp(r"^[\w.+'-]+@([\w-]+\.)+[A-Za-z]{2,}$");
  static final RegExp _personName = RegExp(r"^[\p{L}\s.'-]+$", unicode: true);
  static final RegExp _phone = RegExp(r'^\+?[0-9]{7,15}$');
  static final RegExp _collarId = RegExp(r'^HavaPaw-[A-Za-z0-9-]{2,40}$');

  static bool _blank(String? v) => v == null || v.trim().isEmpty;

  static String? required(String? v) => _blank(v) ? 'v_required'.tr() : null;

  /// Required text with a length range.
  static String? text(String? v, {int min = 1, int max = 100, bool optional = false}) {
    if (_blank(v)) return optional ? null : 'v_required'.tr();
    final length = v!.trim().length;
    if (length < min) return 'v_min_length'.tr(namedArgs: {'min': '$min'});
    if (length > max) return 'v_max_length'.tr(namedArgs: {'max': '$max'});
    return null;
  }

  /// A person's name: letters, spaces, apostrophes, dots and hyphens.
  static String? personName(String? v) {
    final error = text(v, min: 2, max: 50);
    if (error != null) return error;
    if (!_personName.hasMatch(v!.trim())) return 'v_name_letters'.tr();
    return null;
  }

  static String? email(String? v) {
    if (_blank(v)) return 'email_required'.tr();
    final value = v!.trim();
    if (value.length > 254 || !_email.hasMatch(value)) return 'enter_valid_email'.tr();
    return null;
  }

  /// Password for login: only checks that something was typed.
  static String? loginPassword(String? v) =>
      v == null || v.isEmpty ? 'password_required'.tr() : null;

  /// Password for a new account or a password change.
  static String? newPassword(String? v, {String? mustDifferFrom}) {
    if (v == null || v.isEmpty) return 'password_required'.tr();
    if (mustDifferFrom != null && mustDifferFrom.isNotEmpty && v == mustDifferFrom) {
      return 'v_password_same'.tr();
    }
    if (v.length < 8) return 'v_password_length'.tr();
    if (v.length > 64) return 'v_max_length'.tr(namedArgs: {'max': '64'});
    if (!v.contains(RegExp(r'[A-Z]'))) return 'v_password_upper'.tr();
    if (!v.contains(RegExp(r'[a-z]'))) return 'v_password_lower'.tr();
    if (!v.contains(RegExp(r'[0-9]'))) return 'v_password_number'.tr();
    if (v.contains(' ')) return 'v_password_spaces'.tr();
    return null;
  }

  static String? confirmPassword(String? v, String password) {
    if (v == null || v.isEmpty) return 'confirm_password_required'.tr();
    if (v != password) return 'passwords_do_not_match'.tr();
    return null;
  }

  /// Optional phone number: digits with an optional leading +, 7 to 15 digits.
  static String? phone(String? v) {
    if (_blank(v)) return null;
    final digits = v!.replaceAll(RegExp(r'[\s()-]'), '');
    if (!_phone.hasMatch(digits)) return 'v_phone'.tr();
    return null;
  }

  /// A number in [min, max]. Accepts a comma as the decimal separator.
  static String? number(String? v, {required double min, required double max, bool optional = false, String unit = ''}) {
    if (_blank(v)) return optional ? null : 'v_required'.tr();
    final value = parseNumber(v);
    if (value == null) return 'v_number'.tr();
    if (value < min || value > max) {
      return 'v_range'.tr(namedArgs: {'min': _fmt(min), 'max': _fmt(max), 'unit': unit});
    }
    return null;
  }

  static double? parseNumber(String? v) =>
      v == null ? null : double.tryParse(v.trim().replaceAll(',', '.'));

  static String _fmt(double n) => n == n.roundToDouble() ? n.toInt().toString() : n.toString();

  /// Optional collar ID: the ID the collar prints, e.g. HavaPaw-ESP32-7BCC.
  static String? collarId(String? v) {
    if (_blank(v)) return null;
    if (!_collarId.hasMatch(v!.trim())) return 'v_collar_id'.tr();
    return null;
  }

  /// Wi-Fi network name: required, at most 32 characters (802.11 limit).
  static String? wifiSsid(String? v) {
    if (_blank(v)) return 'v_required'.tr();
    if (v!.trim().length > 32) return 'v_max_length'.tr(namedArgs: {'max': '32'});
    return null;
  }

  /// Wi-Fi password: empty for an open network, otherwise 8 to 63 characters (WPA2).
  static String? wifiPassword(String? v) {
    if (v == null || v.isEmpty) return null;
    if (v.length < 8 || v.length > 63) return 'v_wifi_password'.tr();
    return null;
  }
}
