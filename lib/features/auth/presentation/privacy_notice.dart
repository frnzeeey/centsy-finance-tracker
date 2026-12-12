import 'package:flutter/widgets.dart' show IconData;
import 'package:material_symbols_icons/symbols.dart';

/// The privacy notice shown before every sign-in (M5.1b). Drafted from
/// ACCOUNT_AND_AUTHENTICATION and SECURITY_REQUIREMENTS for the product
/// owner to review; kept here, apart from the screen, so the wording can
/// be read and changed in one place. Every sentence must stay true of the
/// build it ships in: updated for sync (M5.3b), cloud backup (M5.6b),
/// account deletion (M5.7), and for codes sent through Gmail and Google
/// Play's own logging (M7.7, docs/release/PRIVACY_POLICY.md).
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
          'your account. It is kept by Supabase, which runs our server, '
          'and the codes are emailed through Google (Gmail).',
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
      icon: Symbols.sync_rounded,
      heading: 'If you turn on sync',
      body:
          'Sync is off until you turn it on. Then your records (not your '
          'attached files) are copied to your account at Supabase so your '
          'other devices can have them. They are encrypted on the way and '
          'in storage, but not end to end, so they can be read on the '
          'server. You can turn sync off at any time.',
    ),
    (
      icon: Symbols.cloud_upload_rounded,
      heading: 'If you turn on cloud backup',
      body:
          'Cloud backup is off until you turn it on. Then a backup of '
          'all your data, attached files included, is uploaded to your '
          'account at Supabase once a day. It is encrypted on this device '
          'with a passphrase only you know before it leaves, so it cannot '
          'be read on the server. Turning it off keeps the backups in your '
          'account.',
    ),
    (
      icon: Symbols.block_rounded,
      heading: 'What we never do',
      body:
          'No ads, no analytics and no tracking. Your email and your '
          'data are never sold or shared for marketing. (If you buy Pro on '
          'Android, Google Play sends Google its own usage data, as it '
          'does for every app sold through Play.)',
    ),
    (
      icon: Symbols.gavel_rounded,
      heading: 'Your rights',
      body:
          'Under the Philippine Data Privacy Act (RA 10173) you can ask '
          'to see, correct or delete what we keep about you. You can '
          'delete your account in Settings → Account at any time: your '
          'synced data and cloud backups are deleted from the server at '
          'once, and your data on this device stays. Signing out also '
          'keeps all your data on this device.',
    ),
  ];

  static const agree = 'Agree and continue';
}
