import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../bootstrap/dependency_injection.dart';
import '../../../../core/errors/failure_message_mapper.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../shared/components/app_avatar.dart';
import '../../../../shared/components/app_button.dart';
import '../../../../shared/components/glass_surface.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../contacts/domain/entities/friend_snapshot.dart';
import '../../../contacts/domain/repositories/friends_repository.dart';
import '../../../conversations/presentation/bloc/conversations_bloc.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../domain/entities/circle_member.dart';
import '../../domain/policies/membership_eligibility_policy.dart';
import '../../domain/repositories/groups_repository.dart';

/// Displays circle members and enforces **owner/admin-only** invite/remove
/// controls backed by [MembershipEligibilityPolicy] and Postgres RPCs.
class CircleInfoScreen extends StatefulWidget {
  const CircleInfoScreen({
    super.key,
    required this.circleId,
    required this.title,
  });

  final String circleId;
  final String title;

  @override
  State<CircleInfoScreen> createState() => _CircleInfoScreenState();
}

class _CircleInfoScreenState extends State<CircleInfoScreen> {
  final _policy = const MembershipEligibilityPolicy();
  List<CircleMember> _members = const [];
  List<UserProfile> _invitableFriends = const [];
  bool _loading = true;

  String get _currentUserId {
    final s = context.read<AuthBloc>().state;
    return s is AuthAuthenticated ? s.user.id : '';
  }

  CircleRole? get _callerRole {
    final me = _currentUserId;
    for (final m in _members) {
      if (m.profile.id == me) return m.role;
    }
    return null;
  }

  bool get _canManage =>
      _callerRole == CircleRole.owner || _callerRole == CircleRole.admin;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!sl.isRegistered<GroupsRepository>()) return;
    setState(() => _loading = true);

    final membersRes = await sl<GroupsRepository>().fetchMembers(
      widget.circleId,
    );
    final members = membersRes is RequestSuccess<List<CircleMember>>
        ? membersRes.data
        : const <CircleMember>[];

    var invitable = const <UserProfile>[];
    if (sl.isRegistered<FriendsRepository>() && _currentUserId.isNotEmpty) {
      final snapRes = await sl<FriendsRepository>().fetchSnapshot(
        _currentUserId,
      );
      if (snapRes is RequestSuccess<FriendSnapshot>) {
        invitable = _policy.eligibleFriends(
          snapshot: snapRes.data,
          existingMemberIds: members.map((m) => m.profile.id).toSet(),
        );
      }
    }

    if (!mounted) return;
    setState(() {
      _members = members;
      _invitableFriends = invitable;
      _loading = false;
    });
  }

  Future<void> _addFriend(UserProfile friend) async {
    final res = await sl<GroupsRepository>().addMember(
      circleId: widget.circleId,
      friendUserId: friend.id,
    );
    if (!mounted) return;
    if (res is RequestFailure<void>) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(FailureMessageMapper.toUserMessage(res.failure)),
        ),
      );
      return;
    }
    if (_currentUserId.isNotEmpty) {
      context.read<ConversationsBloc>().add(
        ConversationsLoadRequested(_currentUserId),
      );
    }
    await _load();
  }

  Future<void> _removeMember(String userId) async {
    final res = await sl<GroupsRepository>().removeMember(
      circleId: widget.circleId,
      userId: userId,
    );
    if (!mounted) return;
    if (res is RequestFailure<void>) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(FailureMessageMapper.toUserMessage(res.failure)),
        ),
      );
      return;
    }
    if (_currentUserId.isNotEmpty) {
      context.read<ConversationsBloc>().add(
        ConversationsLoadRequested(_currentUserId),
      );
    }
    if (userId == _currentUserId) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.canvasGradient),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  Text(
                    'Members (${_members.length})',
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  for (final member in _members)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: GlassSurface(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        borderRadius: AppRadii.borderLg,
                        child: InkWell(
                          borderRadius: AppRadii.borderLg,
                          onTap: () => context.push(
                            AppRoutes.userProfileLocation(member.profile.id),
                            extra: member.profile,
                          ),
                          child: Row(
                            children: [
                              AppAvatar(
                                initials: member.profile.initials,
                                imageProvider:
                                    member.profile.avatarUrl != null &&
                                        member.profile.avatarUrl!.isNotEmpty
                                    ? NetworkImage(member.profile.avatarUrl!)
                                    : null,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      member.profile.effectiveName,
                                      style: textTheme.titleMedium,
                                    ),
                                    Text(
                                      member.role.name.toUpperCase(),
                                      style: textTheme.labelSmall?.copyWith(
                                        color: member.isAdminOrOwner
                                            ? AppColors.primary
                                            : AppColors.textMuted,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (member.profile.id != _currentUserId &&
                                  _policy.canRemoveMember(
                                    callerId: _currentUserId,
                                    callerRole: _callerRole,
                                    targetUserId: member.profile.id,
                                  ))
                                IconButton(
                                  tooltip: 'Remove member',
                                  onPressed: () =>
                                      _removeMember(member.profile.id),
                                  icon: const Icon(
                                    Icons.person_remove_outlined,
                                    color: AppColors.danger,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (_canManage && _invitableFriends.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Invite accepted friends',
                      style: textTheme.labelLarge?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    for (final friend in _invitableFriends)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: GlassSurface(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          borderRadius: AppRadii.borderLg,
                          child: Row(
                            children: [
                              AppAvatar(initials: friend.initials),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  friend.effectiveName,
                                  style: textTheme.titleMedium,
                                ),
                              ),
                              FilledButton(
                                onPressed: () => _addFriend(friend),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primarySoft,
                                  foregroundColor: AppColors.primary,
                                  elevation: 0,
                                  shape: const StadiumBorder(),
                                  minimumSize: const Size(0, 34),
                                ),
                                child: const Text('Invite'),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Leave Circle',
                    variant: AppButtonVariant.secondary,
                    expand: true,
                    onPressed: () => _removeMember(_currentUserId),
                  ),
                ],
              ),
      ),
    );
  }
}
