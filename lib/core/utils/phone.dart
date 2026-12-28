String? normalizeGhanaPhone(String input) {
  final digits = input.replaceAll(RegExp(r'[\s\-()]'), '');

  String? local;
  if (digits.startsWith('+233')) {
    local = digits.substring(4);
  } else if (digits.startsWith('233')) {
    local = digits.substring(3);
  } else if (digits.startsWith('0')) {
    local = digits.substring(1);
  }

  if (local == null) return null;
  if (!RegExp(r'^[1-9]\d{8}$').hasMatch(local)) return null;

  return '+233$local';
}

/// "+233245550143" as people write it: "024 555 0143". Anything else stays
/// as it is.
String displayGhanaPhone(String input) {
  final full = normalizeGhanaPhone(input);
  if (full == null) return input.trim();
  final local = '0${full.substring(4)}';
  return '${local.substring(0, 3)} ${local.substring(3, 6)} '
      '${local.substring(6)}';
}
