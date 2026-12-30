import 'package:equatable/equatable.dart';

/// Domain-safe authenticated user entity (no Supabase SDK types).
final class AuthUser extends Equatable {
  const AuthUser({
    required this.id,
    required this.email,
    this.displayName,
    this.emailConfirmed = false,
  });

  final String id;
  final String email;
  final String? displayName;
  final bool emailConfirmed;

  String get initials {
    final source = (displayName?.trim().isNotEmpty ?? false)
        ? displayName!.trim()
        : email.split('@').first;
    final parts = source
        .split(RegExp(r'[\s._-]+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return source.length >= 2
        ? source.substring(0, 2).toUpperCase()
        : source.toUpperCase();
  }

  @override
  List<Object?> get props => [id, email, displayName, emailConfirmed];
}
