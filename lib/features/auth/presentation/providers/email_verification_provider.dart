import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/email_verification_service.dart';

final emailVerificationServiceProvider = Provider<EmailVerificationService>((
  ref,
) {
  return EmailVerificationService();
});
