import 'package:asodya_ui/asodya_ui.dart';
import 'package:certifications/domain/services/native_auth_service.dart';
import 'package:certifications/domain/services/session_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Shared user avatar loading `/user/avatar/v1/{user_uuid_id}` (`ASB.2`) with
/// a crisp Asodya v3 fallback when no custom avatar photo is set or offline.
class SharedUserAvatar extends StatelessWidget {
  const SharedUserAvatar({
    super.key,
    required this.session,
    this.size = 32,
  });

  final SessionService session;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ext = AsodyaThemeExtension.of(context);
    final colors = ext.colors;
    final avatarUri = session.avatarUri;
    final email = session.email?.trim() ?? '';
    final fallback = _AvatarFallback(
      size: size,
      email: email,
      colors: colors,
    );

    if (avatarUri == null) return fallback;

    final headers = kIsWeb
        ? const <String, String>{}
        : NativeAuthService.instance.headers(avatarUri);

    return ClipRRect(
      borderRadius: AsodyaRadius.controlBorder,
      child: SizedBox(
        width: size,
        height: size,
        child: Image.network(
          avatarUri.toString(),
          key: ValueKey('shared-user-avatar-${session.userUuidId}'),
          width: size,
          height: size,
          fit: BoxFit.cover,
          headers: headers.isEmpty ? null : headers,
          errorBuilder: (_, __, ___) => fallback,
        ),
      ),
    );
  }
}

class _AvatarFallback extends StatelessWidget {
  const _AvatarFallback({
    required this.size,
    required this.email,
    required this.colors,
  });

  final double size;
  final String email;
  final AsodyaColorTokens colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.brandPurple.withValues(alpha: 0.14),
        borderRadius: AsodyaRadius.controlBorder,
        border: Border.all(color: colors.brandPurple.withValues(alpha: 0.35)),
      ),
      child: email.isEmpty
          ? AsodyaIcon(
              AsodyaIcons.user,
              size: size * 0.56,
              color: colors.brandPurple,
            )
          : Text(
              email.characters.first.toUpperCase(),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: colors.brandPurple,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
  }
}
