import 'package:flutter/widgets.dart' show IconData;
import 'package:material_symbols_icons/symbols.dart';

/// The privacy notice shown before every sign-in (M5.1b). Drafted from
/// ACCOUNT_AND_AUTHENTICATION and SECURITY_REQUIREMENTS for the product
/// owner to review; kept here, apart from the screen, so the wording can
/// be read and changed in one place. Every sentence must stay true of the
/// build it ships in: update it when sync (M5.3), cloud backup (M5.6) and
/// account deletion (M5.7) arrive.
abstract final class PrivacyNotice {
  static const title = 'Before you sign in';

  static const intro =
      'An account is optional. Everything in Centsy works without one, '
      'and signing in changes nothing about the data on this device.';

  static const points = <({IconData icon, String heading, String body})>[
    (
      icon: Symbols.mail_rounded,
      heading: 'What we keep',
      body:
          'Your email address, to send you sign-in codes and recognise '
          'your account. Codes are sent through our sign-in provider, '
          'Supabase.',
    ),
    (
      icon: Symbols.encrypted_rounded,
      heading: 'What stays on this device',
      body:
          'Your accounts, transactions, budgets, files and everything '
          'else you enter. Signing in uploads none of it. They stay '
          'encrypted on this device.',
    ),
    (
      icon: Symbols.block_rounded,
      heading: 'What we never do',
      body:
          'No ads, no analytics and no tracking. Your email is never '
          'sold or shared for marketing.',
    ),
    (
      icon: Symbols.gavel_rounded,
      heading: 'Your rights',
      body:
          'Under the Philippine Data Privacy Act (RA 10173) you can ask '
          'to see, correct or delete what we keep about you. Signing '
          'out keeps all your data on this device.',
    ),
  ];

  static const agree = 'Agree and continue';
}
