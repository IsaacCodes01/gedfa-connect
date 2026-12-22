import 'package:gedfa_connect/features/league/domain/ghana_banks.dart';

/// `settings/league.payAccount`: GEDFA's bank account, where clubs pay the
/// season fee (BK). The chairman sets it; clubs only see it. The rules check
/// the same limits as below.
class PayAccount {
  const PayAccount({
    required this.bankId,
    required this.accountName,
    required this.accountNumber,
    required this.branch,
  });

  final String bankId;

  /// "Gomoa East District Football Association"
  final String accountName;

  /// Digits only, no spaces: "1441000123456".
  final String accountNumber;

  /// "Kasoa"
  final String branch;

  GhanaBank? get bank => bankById(bankId);

  /// "GCB Bank" (or the id, if the app no longer knows the bank).
  String get bankName => bank?.name ?? bankId;

  /// "1441 0001 2345 6"
  String get numberText => inGroupsOf4(accountNumber);

  /// "GCB Bank · 1441 0001 2345 6": the history and the bell.
  String get shortText => '$bankName · $numberText';

  Map<String, String> toMap() => {
    'bankId': bankId,
    'accountName': accountName,
    'accountNumber': accountNumber,
    'branch': branch,
  };

  /// Null when it isn't there (not set yet) or isn't a full account.
  static PayAccount? fromMap(Object? data) {
    if (data is! Map) return null;
    final bankId = data['bankId'];
    final name = data['accountName'];
    final number = data['accountNumber'];
    final branch = data['branch'];
    if (bankId is! String ||
        name is! String ||
        number is! String ||
        branch is! String) {
      return null;
    }
    return PayAccount(
      bankId: bankId,
      accountName: name,
      accountNumber: number,
      branch: branch,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PayAccount &&
      other.bankId == bankId &&
      other.accountName == accountName &&
      other.accountNumber == accountNumber &&
      other.branch == branch;

  @override
  int get hashCode => Object.hash(bankId, accountName, accountNumber, branch);

  // ---- the form's checks (BK1). Must match firestore.rules. ----

  static const minDigits = 8;
  static const maxDigits = 20;

  static String? checkName(String value) {
    final s = value.trim();
    if (s.length < 3) return 'Write the name on the account';
    if (s.length > 100) return 'At most 100 letters';
    return null;
  }

  static String? checkNumber(String value) {
    final digits = digitsOnly(value);
    if (digits.length < minDigits || digits.length > maxDigits) {
      return 'An account number has $minDigits to $maxDigits digits';
    }
    return null;
  }

  static String? checkBranch(String value) {
    final s = value.trim();
    if (s.length < 2) return 'Write the branch, like Kasoa';
    if (s.length > 60) return 'At most 60 letters';
    return null;
  }
}

/// "1441 0001 2345 6" → "1441000123456"
String digitsOnly(String value) => value.replaceAll(RegExp(r'\D'), '');

/// "1441000123456" → "1441 0001 2345 6"
String inGroupsOf4(String value) {
  final digits = digitsOnly(value);
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && i % 4 == 0) out.write(' ');
    out.write(digits[i]);
  }
  return out.toString();
}

/// What the second number box says (BK1): nothing until they type, "keep
/// typing" while it is still the start of the first, then match or not.
enum NumberMatch { empty, typing, match, different }

NumberMatch numbersMatch(String first, String again) {
  final a = digitsOnly(first);
  final b = digitsOnly(again);
  if (b.isEmpty) return NumberMatch.empty;
  if (a == b) return NumberMatch.match;
  if (a.startsWith(b)) return NumberMatch.typing;
  return NumberMatch.different;
}

/// One change of the account, as the FA's bell note keeps it (BK5): who,
/// before (null the first time) and now. Saved as one line in the note's
/// `names` ([encode]); [decode] reads it back.
class PayAccountChange {
  const PayAccountChange({
    required this.byName,
    required this.before,
    required this.after,
  });

  /// "Isaac Otabil"
  final String byName;
  final PayAccount? before;
  final PayAccount after;

  static const _sep = '|';

  // A "|" typed in a name would break the line: it becomes "/".
  static String _clean(String s) => s.replaceAll(_sep, '/');

  String encode() => [
    _clean(byName),
    before?.bankId ?? '',
    before?.accountNumber ?? '',
    _clean(before?.branch ?? ''),
    _clean(before?.accountName ?? ''),
    after.bankId,
    after.accountNumber,
    _clean(after.branch),
    _clean(after.accountName),
  ].join(_sep);

  /// Null for a line that isn't one of ours.
  static PayAccountChange? decode(String line) {
    final p = line.split(_sep);
    if (p.length != 9) return null;
    return PayAccountChange(
      byName: p[0],
      before: p[1].isEmpty
          ? null
          : PayAccount(
              bankId: p[1],
              accountNumber: p[2],
              branch: p[3],
              accountName: p[4],
            ),
      after: PayAccount(
        bankId: p[5],
        accountNumber: p[6],
        branch: p[7],
        accountName: p[8],
      ),
    );
  }
}
