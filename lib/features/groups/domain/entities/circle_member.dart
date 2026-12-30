import 'package:equatable/equatable.dart';

import '../../../profile/domain/entities/user_profile.dart';

enum CircleRole { owner, admin, member }

final class CircleMember extends Equatable {
  const CircleMember({required this.profile, required this.role});

  final UserProfile profile;
  final CircleRole role;

  bool get isAdminOrOwner =>
      role == CircleRole.owner || role == CircleRole.admin;

  @override
  List<Object?> get props => [profile, role];
}
