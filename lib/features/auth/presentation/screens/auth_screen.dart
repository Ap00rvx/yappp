import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_motion.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/failure_message_mapper.dart';
import '../../../../shared/components/app_button.dart';
import '../../../../shared/components/app_text_field.dart';
import '../../../../shared/components/glass_surface.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';

enum _AuthMode { signIn, signUp, magicLink }

/// Calm, soft-pastel glass authentication screen matching the
/// *Chat, Connect, Create* onboarding aesthetic.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  _AuthMode _mode = _AuthMode.signIn;
  bool _obscurePassword = true;
  String? _inlineError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || !email.contains('@')) {
      setState(() => _inlineError = 'Enter a valid email address.');
      return;
    }

    if (_mode != _AuthMode.magicLink && password.length < 6) {
      setState(() => _inlineError = 'Password must be at least 6 characters.');
      return;
    }

    setState(() => _inlineError = null);
    final bloc = context.read<AuthBloc>();

    switch (_mode) {
      case _AuthMode.signIn:
        bloc.add(AuthSignInRequested(email: email, password: password));
      case _AuthMode.signUp:
        bloc.add(
          AuthSignUpRequested(
            email: email,
            password: password,
            displayName: _nameController.text.trim(),
          ),
        );
      case _AuthMode.magicLink:
        bloc.add(AuthOtpEmailRequested(email: email));
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: BlocConsumer<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthFailureState) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  FailureMessageMapper.toUserMessage(state.failure),
                ),
              ),
            );
          } else if (state is AuthAwaitingVerification) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Check ${state.email} to continue.')),
            );
          }
        },
        builder: (context, state) {
          final isLoading = state is AuthLoading;
          final glow = switch (_mode) {
            _AuthMode.signIn => AppColors.chatAmbientGlow,
            _AuthMode.signUp => AppColors.connectAmbientGlow,
            _AuthMode.magicLink => AppColors.createAmbientGlow,
          };
          final accent = switch (_mode) {
            _AuthMode.signIn => AppColors.primary,
            _AuthMode.signUp => AppColors.secondary,
            _AuthMode.magicLink => AppColors.tertiary,
          };

          return Stack(
            children: [
              AnimatedContainer(
                duration: AppMotion.effective(context, AppMotion.slow),
                decoration: BoxDecoration(gradient: glow),
              ),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'yappp',
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    context.go(AppRoutes.onboardingPath),
                                child: Text(
                                  'Intro',
                                  style: textTheme.labelLarge?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Text(switch (_mode) {
                            _AuthMode.signIn => 'Welcome back.',
                            _AuthMode.signUp => 'Make a calm\nlittle corner.',
                            _AuthMode.magicLink => 'No password?\nAll good.',
                          }, style: textTheme.displaySmall),
                          const SizedBox(height: AppSpacing.xs),
                          Text(switch (_mode) {
                            _AuthMode.signIn =>
                              'Step back into your circles and quiet moments.',
                            _AuthMode.signUp =>
                              'Create your account and invite the people you trust.',
                            _AuthMode.magicLink =>
                              'We will send a gentle one-tap link to your inbox.',
                          }, style: textTheme.bodyMedium),
                          const SizedBox(height: AppSpacing.lg),
                          _ModeSwitcher(
                            selected: _mode,
                            accent: accent,
                            onChanged: (mode) => setState(() {
                              _mode = mode;
                              _inlineError = null;
                            }),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          GlassSurface(
                            glowColor: accent,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AnimatedSwitcher(
                                  duration: AppMotion.effective(
                                    context,
                                    AppMotion.normal,
                                  ),
                                  child: _mode == _AuthMode.signUp
                                      ? Padding(
                                          key: const ValueKey('name'),
                                          padding: const EdgeInsets.only(
                                            bottom: AppSpacing.md,
                                          ),
                                          child: AppTextField(
                                            controller: _nameController,
                                            label: 'Display name',
                                            hintText: 'How friends see you',
                                            prefixIcon:
                                                Icons.person_outline_rounded,
                                            textInputAction:
                                                TextInputAction.next,
                                          ),
                                        )
                                      : const SizedBox.shrink(
                                          key: ValueKey('no-name'),
                                        ),
                                ),
                                AppTextField(
                                  controller: _emailController,
                                  label: 'Email',
                                  hintText: 'you@domain.com',
                                  keyboardType: TextInputType.emailAddress,
                                  prefixIcon: Icons.alternate_email_rounded,
                                  textInputAction: _mode == _AuthMode.magicLink
                                      ? TextInputAction.done
                                      : TextInputAction.next,
                                  onSubmitted: _mode == _AuthMode.magicLink
                                      ? (_) => _submit()
                                      : null,
                                ),
                                if (_mode != _AuthMode.magicLink) ...[
                                  const SizedBox(height: AppSpacing.md),
                                  AppTextField(
                                    controller: _passwordController,
                                    label: 'Password',
                                    hintText: 'At least 6 characters',
                                    obscureText: _obscurePassword,
                                    prefixIcon: Icons.lock_outline_rounded,
                                    textInputAction: TextInputAction.done,
                                    onSubmitted: (_) => _submit(),
                                    suffix: IconButton(
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: AppColors.textMuted,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ],
                                if (_inlineError != null) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    _inlineError!,
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: AppColors.danger,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: AppSpacing.lg),
                                AppButton(
                                  label: switch (_mode) {
                                    _AuthMode.signIn => 'Sign in',
                                    _AuthMode.signUp => 'Create account',
                                    _AuthMode.magicLink => 'Send magic link',
                                  },
                                  isLoading: isLoading,
                                  expand: true,
                                  onPressed: isLoading ? null : _submit,
                                ),
                              ],
                            ),
                          ),
                          if (state is AuthAwaitingVerification) ...[
                            const SizedBox(height: AppSpacing.md),
                            GlassSurface(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              borderColor: AppColors.secondary.withValues(
                                alpha: 0.4,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.mark_email_read_outlined,
                                    color: AppColors.secondary,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      'Link sent to ${state.email}. Open it on this device to finish signing in.',
                                      style: textTheme.bodyMedium,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          Center(
                            child: Text(
                              'Private by design · No feeds · No pressure',
                              style: textTheme.labelSmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ModeSwitcher extends StatelessWidget {
  const _ModeSwitcher({
    required this.selected,
    required this.accent,
    required this.onChanged,
  });

  final _AuthMode selected;
  final Color accent;
  final ValueChanged<_AuthMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated.withValues(alpha: 0.9),
        borderRadius: AppRadii.borderPill,
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          for (final entry in const [
            (_AuthMode.signIn, 'Sign in'),
            (_AuthMode.signUp, 'Sign up'),
            (_AuthMode.magicLink, 'Magic link'),
          ])
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(entry.$1),
                child: AnimatedContainer(
                  duration: AppMotion.effective(context, AppMotion.fast),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selected == entry.$1
                        ? accent.withValues(alpha: 0.22)
                        : Colors.transparent,
                    borderRadius: AppRadii.borderPill,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    entry.$2,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontSize: 13,
                      color: selected == entry.$1
                          ? AppColors.textPrimary
                          : AppColors.textMuted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
