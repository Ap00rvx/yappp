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
import '../../../auth/presentation/bloc/auth_event.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../media/data/media_service.dart';
import '../bloc/profile_bloc.dart';

/// Calm profile editor with avatar photo upload & account actions.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _displayNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _bioController = TextEditingController();
  String? _userId;
  bool _hydrated = false;
  bool _uploadingAvatar = false;

  @override
  void initState() {
    super.initState();
    final authState = context.read<AuthBloc>().state;
    if (authState is AuthAuthenticated) {
      _userId = authState.user.id;
      context.read<ProfileBloc>().add(ProfileLoadRequested(authState.user.id));
    }
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _save({String? avatarUrl}) {
    final id = _userId;
    if (id == null) return;
    context.read<ProfileBloc>().add(
      ProfileUpdateRequested(
        userId: id,
        displayName: _displayNameController.text,
        username: _usernameController.text,
        bio: _bioController.text,
        avatarUrl: avatarUrl,
      ),
    );
  }

  Future<void> _pickAndUploadAvatar() async {
    final id = _userId;
    if (id == null || _uploadingAvatar || !sl.isRegistered<MediaService>()) {
      return;
    }
    final media = await sl<MediaService>().pickImage(
      maxWidth: 640,
      imageQuality: 85,
    );
    if (media == null || !mounted) return;

    setState(() => _uploadingAvatar = true);
    final result = await sl<MediaService>().uploadAvatar(
      userId: id,
      media: media,
    );
    if (!mounted) return;
    setState(() => _uploadingAvatar = false);

    switch (result) {
      case RequestSuccess(:final data):
        _save(avatarUrl: data);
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
    final authState = context.watch<AuthBloc>().state;
    final authUser = authState is AuthAuthenticated ? authState.user : null;

    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: AppColors.createAmbientGlow),
          ),
        ),
        SafeArea(
          child: BlocConsumer<ProfileBloc, ProfileState>(
            listener: (context, state) {
              if (state is ProfileLoaded && !_hydrated) {
                _hydrated = true;
                _displayNameController.text = state.profile.displayName;
                _usernameController.text = state.profile.username ?? '';
                _bioController.text = state.profile.bio;
              }
              if (state is ProfileLoaded && state.saved) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Profile saved.')));
              } else if (state is ProfileFailureState) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      FailureMessageMapper.toUserMessage(state.failure),
                    ),
                  ),
                );
              }
            },
            builder: (context, state) {
              final profile = state is ProfileLoaded ? state.profile : null;
              final isSaving = state is ProfileLoaded && state.isSaving;
              final avatarUrl = profile?.avatarUrl;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  100,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Create & You',
                                style: textTheme.displaySmall,
                              ),
                              Text(
                                'Shape how your close circle sees you',
                                style: textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        IconButton.filledTonal(
                          tooltip: 'Settings',
                          onPressed: () => context.push(AppRoutes.settingsPath),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.primarySoft,
                            foregroundColor: AppColors.primary,
                          ),
                          icon: const Icon(Icons.settings_outlined),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Center(
                      child: Column(
                        children: [
                          GestureDetector(
                            onTap: _pickAndUploadAvatar,
                            child: Stack(
                              alignment: Alignment.bottomRight,
                              children: [
                                AppAvatar(
                                  initials:
                                      profile?.initials ??
                                      authUser?.initials ??
                                      'YA',
                                  imageProvider:
                                      avatarUrl != null && avatarUrl.isNotEmpty
                                      ? NetworkImage(avatarUrl)
                                      : null,
                                  size: 88,
                                  showRing: true,
                                  isOnline: true,
                                ),
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: AppColors.charcoal,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
                                  ),
                                  child: _uploadingAvatar
                                      ? const Padding(
                                          padding: EdgeInsets.all(5),
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.camera_alt_outlined,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            profile?.effectiveName ??
                                authUser?.displayName ??
                                'yappp member',
                            style: textTheme.headlineSmall,
                          ),
                          Text(
                            authUser?.email ?? '',
                            style: textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    GlassSurface(
                      glowColor: AppColors.primary,
                      child: Column(
                        children: [
                          AppTextField(
                            controller: _displayNameController,
                            label: 'Display name',
                            hintText: 'Your name',
                            prefixIcon: Icons.person_outline_rounded,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppTextField(
                            controller: _usernameController,
                            label: 'Username',
                            hintText: 'lowercase handle',
                            prefixIcon: Icons.alternate_email_rounded,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          AppTextField(
                            controller: _bioController,
                            label: 'Short note',
                            hintText: 'What are you into lately?',
                            prefixIcon: Icons.auto_awesome_outlined,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          AppButton(
                            label: 'Save profile',
                            isLoading: isSaving,
                            expand: true,
                            onPressed: isSaving ? null : _save,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Sign out',
                      variant: AppButtonVariant.secondary,
                      expand: true,
                      onPressed: () => context.read<AuthBloc>().add(
                        const AuthSignOutRequested(),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
