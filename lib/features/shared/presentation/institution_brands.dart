import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

/// Banks and e-wallets Centsy recognises by name (redesign N2, ADR-059),
/// so an account card can carry the institution's colour and monogram.
///
/// Brand-inspired, not official: a colour close to the institution's own
/// and a monogram drawn by Centsy. No logos are bundled; [InstitutionBrand.logoAsset]
/// is the slot for one used with permission.
///
/// Nothing is stored but the name: the account's `institution` text is
/// matched here each time it is drawn ([InstitutionBrands.match]), so a
/// typed name, an imported one and a synced one all resolve the same way,
/// and a name Centsy doesn't know simply has no brand.

/// What an institution offers, to list the likely ones first.
enum InstitutionType { bank, ewallet }

@immutable
class InstitutionBrand {
  const InstitutionBrand({
    required this.id,
    required this.name,
    required this.monogram,
    required this.color,
    required this.type,
    this.aliases = const [],
    this.logoAsset,
  });

  /// Stable key (tests, a future logo file name).
  final String id;

  /// The name written into the account ("BPI").
  final String name;

  /// Other names people type ("Bank of the Philippine Islands").
  final List<String> aliases;

  /// One to four characters drawn on the card.
  final String monogram;

  /// The card fill. Ink on it is [CardInk.on]: 4.5:1 or more (tested).
  final Color color;
  final InstitutionType type;

  /// An official logo, only with the institution's permission. None yet.
  final String? logoAsset;
}

abstract final class InstitutionBrands {
  static const all = [
    // Banks.
    InstitutionBrand(
      id: 'bdo',
      name: 'BDO',
      aliases: ['BDO Unibank', 'Banco de Oro'],
      monogram: 'BDO',
      color: Color(0xFF0B3C8C),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'bpi',
      name: 'BPI',
      aliases: ['Bank of the Philippine Islands'],
      monogram: 'BPI',
      color: Color(0xFFA6192E),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'metrobank',
      name: 'Metrobank',
      aliases: ['Metropolitan Bank', 'Metropolitan Bank and Trust'],
      monogram: 'MB',
      color: Color(0xFF1A4C9C),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'landbank',
      name: 'Landbank',
      aliases: ['Land Bank', 'Land Bank of the Philippines'],
      monogram: 'LB',
      color: Color(0xFF1E7B3C),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'pnb',
      name: 'PNB',
      aliases: ['Philippine National Bank'],
      monogram: 'PNB',
      color: Color(0xFF12355B),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'securitybank',
      name: 'Security Bank',
      monogram: 'SB',
      color: Color(0xFF005B9A),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'unionbank',
      name: 'UnionBank',
      aliases: ['Union Bank', 'Union Bank of the Philippines'],
      monogram: 'UB',
      color: Color(0xFFE8730C),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'rcbc',
      name: 'RCBC',
      aliases: ['Rizal Commercial Banking Corporation'],
      monogram: 'RCBC',
      color: Color(0xFF1B3F8F),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'chinabank',
      name: 'China Bank',
      aliases: ['Chinabank', 'China Banking Corporation'],
      monogram: 'CB',
      color: Color(0xFFC8102E),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'eastwest',
      name: 'EastWest',
      aliases: ['EastWest Bank', 'East West Bank'],
      monogram: 'EW',
      color: Color(0xFF6D2077),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'psbank',
      name: 'PSBank',
      aliases: ['Philippine Savings Bank'],
      monogram: 'PS',
      color: Color(0xFF00468B),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'gotyme',
      name: 'GoTyme Bank',
      aliases: ['GoTyme'],
      monogram: 'GT',
      color: Color(0xFF00857C),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'seabank',
      name: 'SeaBank',
      aliases: ['Sea Bank'],
      monogram: 'SEA',
      color: Color(0xFFE8582A),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'cimb',
      name: 'CIMB',
      aliases: ['CIMB Bank'],
      monogram: 'CIMB',
      color: Color(0xFFB5121B),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'hsbc',
      name: 'HSBC',
      monogram: 'HSBC',
      color: Color(0xFFDB0011),
      type: InstitutionType.bank,
    ),
    InstitutionBrand(
      id: 'citi',
      name: 'Citi',
      aliases: ['Citibank'],
      monogram: 'Citi',
      color: Color(0xFF0B5FA5),
      type: InstitutionType.bank,
    ),
    // E-wallets.
    InstitutionBrand(
      id: 'gcash',
      name: 'GCash',
      aliases: ['G-Cash'],
      monogram: 'G',
      color: Color(0xFF0057E4),
      type: InstitutionType.ewallet,
    ),
    InstitutionBrand(
      id: 'maya',
      name: 'Maya',
      aliases: ['PayMaya'],
      monogram: 'M',
      color: Color(0xFF00A859),
      type: InstitutionType.ewallet,
    ),
    InstitutionBrand(
      id: 'shopeepay',
      name: 'ShopeePay',
      aliases: ['Shopee Pay'],
      monogram: 'SP',
      color: Color(0xFFEE4D2D),
      type: InstitutionType.ewallet,
    ),
    InstitutionBrand(
      id: 'grabpay',
      name: 'GrabPay',
      aliases: ['Grab Pay'],
      monogram: 'GP',
      color: Color(0xFF00A64F),
      type: InstitutionType.ewallet,
    ),
    InstitutionBrand(
      id: 'paypal',
      name: 'PayPal',
      monogram: 'PP',
      color: Color(0xFF003087),
      type: InstitutionType.ewallet,
    ),
    InstitutionBrand(
      id: 'wise',
      name: 'Wise',
      aliases: ['TransferWise'],
      monogram: 'W',
      color: Color(0xFF9FE870),
      type: InstitutionType.ewallet,
    ),
  ];

  static final Map<String, InstitutionBrand> _byKey = {
    for (final b in all)
      for (final n in [b.name, ...b.aliases]) _key(n): b,
  };

  /// Lowercase letters and digits only: "Land Bank" and "landbank" match.
  static String _key(String s) =>
      s.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

  /// The brand named [institution] (by name or alias, ignoring case,
  /// spaces and punctuation), or null.
  static InstitutionBrand? match(String? institution) {
    if (institution == null) return null;
    final key = _key(institution);
    return key.isEmpty ? null : _byKey[key];
  }

  /// Brands whose name or an alias contains [query] (same matching as
  /// [match]), the ones that fit [kind] first, then by name. An empty
  /// query lists them all.
  static List<InstitutionBrand> search(String query, {AccountKind? kind}) {
    final q = _key(query);
    final hits = [
      for (final b in all)
        if (q.isEmpty || [b.name, ...b.aliases].any((n) => _key(n).contains(q)))
          b,
    ];
    final preferred = switch (kind) {
      AccountKind.ewallet => InstitutionType.ewallet,
      null => null,
      _ => InstitutionType.bank,
    };
    int rank(InstitutionBrand b) {
      final starts = q.isNotEmpty && _key(b.name).startsWith(q) ? 0 : 1;
      final fits = preferred == null || b.type == preferred ? 0 : 2;
      return fits + starts;
    }

    return hits..sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  }
}

/// A monogram for any name: a known brand's, else the initials of the
/// first two words ("Tonik Digital" → "TD"), else its first letter.
String monogramFor(String name) {
  final brand = InstitutionBrands.match(name);
  if (brand != null) return brand.monogram;
  final words = name
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && RegExp('[A-Za-z0-9]').hasMatch(w))
      .toList();
  if (words.isEmpty) return '';
  String initial(String w) =>
      w.characters.firstWhere((ch) => RegExp('[A-Za-z0-9]').hasMatch(ch));
  return words.take(2).map(initial).join().toUpperCase();
}
