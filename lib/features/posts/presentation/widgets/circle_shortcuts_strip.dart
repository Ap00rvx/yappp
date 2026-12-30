import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../bootstrap/dependency_injection.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../shared/components/press_scale.dart';
import '../../../../shared/enums/conversation_type.dart';
import '../../../conversations/domain/entities/conversation.dart';
import '../../../conversations/presentation/bloc/conversations_bloc.dart';
import '../../../groups/domain/entities/circle_member.dart';
import '../../../groups/domain/repositories/groups_repository.dart';

/// Compact horizontal row of **frosted-glass circle shortcuts** with stacked
/// member avatars and **no circle name**, styled for the calm blush feed.
class CircleShortcutsStrip extends StatefulWidget {
  const CircleShortcutsStrip({super.key, this.onAfterNavigate});

  final VoidCallback? onAfterNavigate;

  @override
  State<CircleShortcutsStrip> createState() => _CircleShortcutsStripState();
}

class _CircleShortcutsStripState extends State<CircleShortcutsStrip> {
  final Map<String, List<CircleMember>> _membersCache = {};
  final Set<String> _fetchingIds = {};

  void _ensureMembersLoaded(String circleId) {
    if (_membersCache.containsKey(circleId) ||
        _fetchingIds.contains(circleId) ||
        !sl.isRegistered<GroupsRepository>()) {
      return;
    }
    _fetchingIds.add(circleId);
    sl<GroupsRepository>().fetchMembers(circleId).then((res) {
      if (!mounted) return;
      _fetchingIds.remove(circleId);
      if (res is RequestSuccess<List<CircleMember>>) {
        setState(() => _membersCache[circleId] = res.data);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ConversationsBloc, ConversationsState>(
      builder: (context, state) {
        final circles = state is ConversationsLoaded
            ? state.conversations
                  .where((c) => c.type == ConversationType.group)
                  .toList(growable: false)
            : const <Conversation>[];

        if (circles.isEmpty) {
          return const SizedBox.shrink();
        }

        for (final circle in circles) {
          _ensureMembersLoaded(circle.id);
        }

        return SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: circles.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              if (index == circles.length) {
                return _GlassCircleAddButton(
                  onTap: () async {
                    await context.push(AppRoutes.createCirclePath);
                    widget.onAfterNavigate?.call();
                  },
                );
              }

              final circle = circles[index];
              final members = _membersCache[circle.id] ?? const [];
              return _GlassCircleShortcut(
                circle: circle,
                members: members,
                onTap: () async {
                  await context.push(
                    AppRoutes.conversationLocation(circle.id),
                    extra: circle.displayTitle,
                  );
                  widget.onAfterNavigate?.call();
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _GlassCircleShortcut extends StatelessWidget {
  const _GlassCircleShortcut({
    required this.circle,
    required this.members,
    required this.onTap,
  });

  final Conversation circle;
  final List<CircleMember> members;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final visible = members.take(3).toList(growable: false);
    final overflow = members.length > 3 ? members.length - 3 : 0;
    const avatarSize = 30.0;
    const overlap = 11.0;

    final stackCount = visible.isEmpty ? 1 : visible.length;
    final extraBadge = overflow > 0 ? 1 : 0;
    final totalWidth =
        avatarSize + ((stackCount + extraBadge - 1) * (avatarSize - overlap));

    return Tooltip(
      message: circle.displayTitle,
      child: PressScale(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: AppRadii.borderPill,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.09),
                borderRadius: AppRadii.borderPill,
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.32),
                  width: 1.1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.16),
                    blurRadius: 16,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: SizedBox(
                width: totalWidth,
                height: avatarSize,
                child: Stack(
                  children: [
                    if (visible.isEmpty)
                      _StackedAvatar(
                        initials: circle.initials,
                        size: avatarSize,
                      )
                    else
                      for (var i = 0; i < visible.length; i++)
                        Positioned(
                          left: i * (avatarSize - overlap),
                          child: _StackedAvatar(
                            initials: visible[i].profile.initials,
                            avatarUrl: visible[i].profile.avatarUrl,
                            size: avatarSize,
                          ),
                        ),
                    if (overflow > 0)
                      Positioned(
                        left: visible.length * (avatarSize - overlap),
                        child: Container(
                          width: avatarSize,
                          height: avatarSize,
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '+$overflow',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StackedAvatar extends StatelessWidget {
  const _StackedAvatar({
    required this.initials,
    required this.size,
    this.avatarUrl,
  });

  final String initials;
  final String? avatarUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final hasImage = avatarUrl != null && avatarUrl!.isNotEmpty;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primarySoft,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: ClipOval(
        child: hasImage
            ? Image.network(avatarUrl!, fit: BoxFit.cover)
            : Center(
                child: Text(
                  initials,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
      ),
    );
  }
}

class _GlassCircleAddButton extends StatelessWidget {
  const _GlassCircleAddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'New circle',
      child: PressScale(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: AppRadii.borderPill,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.38),
                  width: 1.1,
                ),
              ),
              child: const Icon(
                Icons.group_add_outlined,
                color: AppColors.primary,
                size: 19,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
