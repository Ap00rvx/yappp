import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/components/app_avatar.dart';
import '../../../../shared/components/glass_surface.dart';
import '../../../../shared/components/voice_note_player.dart';
import '../../domain/entities/post.dart';

/// Calm, minimal post detail view showing only the author and full post
/// details — intentionally free of likes, counts, or comparison metrics.
class PostDetailScreen extends StatelessWidget {
  const PostDetailScreen({super.key, required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasImage = post.imageUrl != null && post.imageUrl!.isNotEmpty;
    final accentBg =
        AppColors.postCardPalette[post.cardColorIndex %
            AppColors.postCardPalette.length];

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(backgroundColor: Colors.transparent),
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.canvasGradient),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasImage)
                  Hero(
                    tag: 'post-image-${post.id}',
                    child: ClipRRect(
                      borderRadius: AppRadii.borderXl,
                      child: Image.network(
                        post.imageUrl!,
                        width: double.infinity,
                        height: 300,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            Container(height: 180, color: accentBg),
                      ),
                    ),
                  )
                else
                  Container(
                    height: 110,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: accentBg,
                      borderRadius: AppRadii.borderXl,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [accentBg.withValues(alpha: 0.86), accentBg],
                      ),
                    ),
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    alignment: Alignment.bottomLeft,
                    child: Text(
                      post.formattedDate,
                      style: textTheme.labelLarge?.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                GlassSurface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          AppAvatar(
                            initials: post.initials,
                            imageProvider:
                                post.authorAvatarUrl != null &&
                                    post.authorAvatarUrl!.isNotEmpty
                                ? NetworkImage(post.authorAvatarUrl!)
                                : null,
                            size: 46,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  post.authorName,
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${post.authorHandle} · ${post.formattedDate}',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: const BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: AppRadii.borderPill,
                            ),
                            child: Text(
                              post.tone,
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (post.title.trim().isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          post.title,
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                      ],
                      if (post.audioUrl != null &&
                          post.audioUrl!.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.md),
                        VoiceNotePlayer(
                          audioUrl: post.audioUrl,
                          durationSeconds: post.durationSeconds ?? 0,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        post.body,
                        style: textTheme.bodyLarge?.copyWith(
                          color: AppColors.textPrimary,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
