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
import '../../../../shared/components/app_text_field.dart';
import '../../../../shared/components/glass_surface.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../contacts/domain/entities/friend_snapshot.dart';
import '../../../contacts/domain/repositories/friends_repository.dart';
import '../../../conversations/domain/entities/conversation.dart';
import '../../../conversations/presentation/bloc/conversations_bloc.dart';
import '../../../profile/domain/entities/user_profile.dart';
import '../../domain/policies/membership_eligibility_policy.dart';
import '../../domain/repositories/groups_repository.dart';

/// Creates a new Social Circle using only **accepted friends** enforced by
/// [MembershipEligibilityPolicy] and mirrored by the `create_circle` RPC.
class CreateCircleScreen extends StatefulWidget {
  const CreateCircleScreen({super.key});

  @override
  State<CreateCircleScreen> createState() => _CreateCircleScreenState();
}

class _CreateCircleScreenState extends State<CreateCircleScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _policy = const MembershipEligibilityPolicy();

  List<UserProfile> _eligibleFriends = const [];
  final Set<String> _selectedIds = <String>{};
  bool _loadingFriends = true;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _loadFriends();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadFriends() async {
    final authState = context.read<AuthBloc>().state;
    if (authState is! AuthAuthenticated ||
        !sl.isRegistered<FriendsRepository>()) {
      setState(() => _loadingFriends = false);
      return;
    }

    final res = await sl<FriendsRepository>().fetchSnapshot(authState.user.id);
    if (!mounted) return;

    final friends = res is RequestSuccess<FriendSnapshot>
        ? _policy.eligibleFriends(snapshot: res.data)
        : const <UserProfile>[];
    setState(() {
      _eligibleFriends = friends;
      _loadingFriends = false;
    });
  }

  Future<void> _create() async {
    final title = _titleController.text.trim();
    if (title.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Circle name must be at least 2 characters.'),
        ),
      );
      return;
    }
    if (!sl.isRegistered<GroupsRepository>()) return;

    setState(() => _creating = true);
    final res = await sl<GroupsRepository>().createCircle(
      title: title,
      description: _descriptionController.text,
      friendMemberIds: _selectedIds.toList(growable: false),
    );
    if (!mounted) return;
    setState(() => _creating = false);

    switch (res) {
      case RequestSuccess<Conversation>(:final data):
        final authState = context.read<AuthBloc>().state;
        if (authState is AuthAuthenticated) {
          context.read<ConversationsBloc>().add(
            ConversationsLoadRequested(authState.user.id),
          );
        }
        context.pushReplacement(
          AppRoutes.conversationLocation(data.id),
          extra: data.displayTitle,
        );
      case RequestFailure(:final failure):
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(FailureMessageMapper.toUserMessage(failure))),
        );
      case RequestCancelled():
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('New Circle')),
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.canvasGradient),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            GlassSurface(
              child: Column(
                children: [
                  AppTextField(
                    controller: _titleController,
                    label: 'Circle name',
                    hintText: 'Sunday Film Club',
                    prefixIcon: Icons.groups_2_outlined,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _descriptionController,
                    label: 'Short note (optional)',
                    hintText: 'What brings this circle together?',
                    prefixIcon: Icons.auto_awesome_outlined,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Invite friends (accepted friends only)',
              style: textTheme.labelLarge?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            if (_loadingFriends)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_eligibleFriends.isEmpty)
              GlassSurface(
                child: Text(
                  'No accepted friends yet. Accept or add friends in Connect first.',
                  style: textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              )
            else
              for (final friend in _eligibleFriends)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: GlassSurface(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    borderRadius: AppRadii.borderLg,
                    child: CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      activeColor: AppColors.charcoal,
                      value: _selectedIds.contains(friend.id),
                      onChanged: (checked) => setState(() {
                        if (checked == true) {
                          _selectedIds.add(friend.id);
                        } else {
                          _selectedIds.remove(friend.id);
                        }
                      }),
                      secondary: AppAvatar(
                        initials: friend.initials,
                        imageProvider:
                            friend.avatarUrl != null &&
                                friend.avatarUrl!.isNotEmpty
                            ? NetworkImage(friend.avatarUrl!)
                            : null,
                      ),
                      title: Text(
                        friend.effectiveName,
                        style: textTheme.titleMedium,
                      ),
                      subtitle: friend.username != null
                          ? Text('@${friend.username}')
                          : null,
                    ),
                  ),
                ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'Create Circle',
              isLoading: _creating,
              expand: true,
              onPressed: _creating ? null : _create,
            ),
          ],
        ),
      ),
    );
  }
}
