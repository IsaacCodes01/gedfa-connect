import 'dart:ui' show Color;

/// One bank GEDFA can hold its account in (BK, Isaac 22 Dec 2026).
class GhanaBank {
  const GhanaBank({
    required this.id,
    required this.name,
    required this.initials,
    required this.colour,
  });

  /// Saved in `settings/league.payAccount.bankId`; the rules list the same
  /// ids. The logo is `assets/images/banks/<id>.png`.
  final String id;

  /// "GCB Bank"
  final String name;

  /// "GCB": on the coloured badge when the logo file is missing.
  final String initials;

  /// The bank's own colour, for that badge (a real-world colour, like kits).
  final Color colour;

  String get logoAsset => 'assets/images/banks/$id.png';

  /// "GCB Bank" without " Ghana", for small places ("Ecobank", "Absa Bank").
  String get shortName => name.endsWith(' Ghana')
      ? name.substring(0, name.length - ' Ghana'.length)
      : name;
}

/// Only the banks whose logos Isaac put in `assets/images/banks/` (not the
/// whole Bank of Ghana list, and not the Bank of Ghana itself). To add a
/// bank: its logo as `<id>.png`, a line here, and the id in
/// `firestore.rules` (`knownBankIds`).
const ghanaBanks = <GhanaBank>[
  GhanaBank(id: 'absa', name: 'Absa Bank Ghana', initials: 'ABSA', colour: Color(0xFFDC0032)),
  GhanaBank(id: 'access', name: 'Access Bank Ghana', initials: 'ACC', colour: Color(0xFFF37021)),
  GhanaBank(id: 'adb', name: 'Agricultural Development Bank', initials: 'ADB', colour: Color(0xFF2E7D32)),
  GhanaBank(id: 'calbank', name: 'CalBank', initials: 'CAL', colour: Color(0xFFF5A800)),
  GhanaBank(id: 'cbg', name: 'Consolidated Bank Ghana', initials: 'CBG', colour: Color(0xFFC8102E)),
  GhanaBank(id: 'ecobank', name: 'Ecobank Ghana', initials: 'ECO', colour: Color(0xFF00567D)),
  GhanaBank(id: 'fidelity', name: 'Fidelity Bank Ghana', initials: 'FBL', colour: Color(0xFFF58220)),
  GhanaBank(id: 'fab', name: 'First Atlantic Bank', initials: 'FAB', colour: Color(0xFF5B2A5E)),
  GhanaBank(id: 'gcb', name: 'GCB Bank', initials: 'GCB', colour: Color(0xFFE3A600)),
  GhanaBank(id: 'gnbank', name: 'GN Bank', initials: 'GN', colour: Color(0xFF7A1F1F)),
  GhanaBank(id: 'gtbank', name: 'GTBank Ghana', initials: 'GTB', colour: Color(0xFFDE4A09)),
  GhanaBank(id: 'stanbic', name: 'Stanbic Bank Ghana', initials: 'SBG', colour: Color(0xFF0033A1)),
];

/// The bank with [id], or null (an id the app no longer knows).
GhanaBank? bankById(String? id) {
  for (final bank in ghanaBanks) {
    if (bank.id == id) return bank;
  }
  return null;
}

/// The picker's search (BK2): the name or the initials, any case.
List<GhanaBank> searchBanks(String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return ghanaBanks;
  return [
    for (final bank in ghanaBanks)
      if (bank.name.toLowerCase().contains(q) ||
          bank.initials.toLowerCase().contains(q))
        bank,
  ];
}
