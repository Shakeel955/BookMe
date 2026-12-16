import 'package:flutter/foundation.dart';

/// Support contact shown in the profile and on the privacy page.
const supportEmail = 'support@bookme.app';

const _privacyUrl = String.fromEnvironment('PRIVACY_URL');

/// The privacy page is served by Firebase Hosting at /privacy. On the web the
/// app opens it on its own origin; mobile builds receive the full address
/// through --dart-define=PRIVACY_URL=https://YOUR-SITE/privacy.
Uri? privacyPolicyUri() {
  if (kIsWeb) return Uri.base.resolve('/privacy');
  return _privacyUrl.isEmpty ? null : Uri.tryParse(_privacyUrl);
}
