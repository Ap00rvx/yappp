import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../shared/components/app_avatar.dart';
import '../../../../shared/components/voice_note_player.dart';
import '../../domain/entities/post.dart';

/// Editorial journal-style post detail view — calm, spacious, and strictly
/// free of likes, counts, comments, or comparison metrics.
class PostDetailScreen extends StatelessWidget {
  const PostDetailScreen({
    super.key,
    required this.post,
    this.isOwner = false,
    this.onEdit,
    this.onDelete,
  });

  final Post post;
  final bool isOwner;
  final Future<Post?> Function(String title, String body)? onEdit;
  final Future<bool> Function()? onDelete;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasImage = post.imageUrl != null && post.imageUrl!.isNotEmpty;
    final hasAudio = post.audioUrl != null && post.audioUrl!.isNotEmpty;
    final hasAvatar =
        post.authorAvatarUrl != null && post.authorAvatarUrl!.isNotEmpty;
    final accentBg =
        AppColors.postCardPalette[post.cardColorIndex %
            AppColors.postCardPalette.length];

    return Scaffold(
      backgroundColor: const Color(0xFFFAF6F7),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: hasImage ? 380 : 210,
            pinned: true,
            stretch: true,
            backgroundColor: const Color(0xFFFAF6F7),
            elevation: 0,
            scrolledUnderElevation: 0,
            leadingWidth: 68,
            titleSpacing: 4,
            title: Container(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.88),
                borderRadius: AppRadii.borderPill,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppAvatar(
                    initials: post.initials,
                    imageProvider: hasAvatar
                        ? NetworkImage(post.authorAvatarUrl!)
                        : null,
                    size: 28,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    post.authorHandle,
                    style: textTheme.labelLarge?.copyWith(
                      color: AppColors.charcoal,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            leading: Padding(
              padding: const EdgeInsets.only(left: 16, top: 8, bottom: 8),
              child: _GhostedCircleButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
            actions: [
              if (isOwner && (onEdit != null || onDelete != null))
                Padding(
                  padding: const EdgeInsets.only(right: 16, top: 8, bottom: 8),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.88),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_horiz_rounded,
                        color: AppColors.charcoal,
                        size: 20,
                      ),
                      onSelected: (value) async {
                        if (value == 'edit' && onEdit != null) {
                          await _showEditDialog(context);
                        } else if (value == 'delete' && onDelete != null) {
                          await _confirmDelete(context);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ),
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(32),
                ),
                child: hasImage
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Hero(
                            tag: 'post-image-${post.id}',
                            child: Image.network(
                              post.imageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  Container(color: accentBg),
                            ),
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.18),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.22),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  accentBg.withValues(alpha: 0.85),
                                  accentBg,
                                  accentBg.withValues(alpha: 0.92),
                                ],
                              ),
                            ),
                          ),
                          CustomPaint(
                            painter: _DetailBackdropPainter(
                              variant: post.cardColorIndex % 4,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            sliver: SliverList.list(
              children: [
                // Tracked uppercase editorial metadata eyebrow
                Text(
                  '${post.tone.toUpperCase()}  ·  ${post.formattedDate.toUpperCase()}',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.6,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),

                // Oversized editorial headline
                if (post.title.trim().isNotEmpty) ...[
                  Text(
                    post.title,
                    style: textTheme.displaySmall?.copyWith(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      height: 1.14,
                      letterSpacing: -0.9,
                      color: AppColors.charcoal,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],

                // Hairline structural rule + minimal author anchor
                const Divider(color: AppColors.borderSubtle, height: 1),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    AppAvatar(
                      initials: post.initials,
                      imageProvider: hasAvatar
                          ? NetworkImage(post.authorAvatarUrl!)
                          : null,
                      size: 42,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            post.authorName,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.charcoal,
                            ),
                          ),
                          Text(
                            post.authorHandle,
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // Multi-asset companion audio bar
                if (hasAudio) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'VOICE NOTE',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                            fontSize: 10.5,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        VoiceNotePlayer(
                          audioUrl: post.audioUrl,
                          durationSeconds: post.durationSeconds ?? 0,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                // Journal narrative body with generous line-height & subtle drop-cap
                _EditorialBodyText(body: post.body),

                const SizedBox(height: AppSpacing.xxl),
                const Divider(color: AppColors.borderSubtle, height: 1),
                const SizedBox(height: AppSpacing.md),
                Center(
                  child: Text(
                    'A QUIET MOMENT SHARED WITH FRIENDS',
                    style: textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.4,
                      fontSize: 10,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete post?'),
        content: const Text('This removes it from your feed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      final ok = await onDelete!();
      if (ok && context.mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _showEditDialog(BuildContext context) async {
    final titleCtrl = TextEditingController(text: post.title);
    final bodyCtrl = TextEditingController(text: post.body);
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Edit post'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: bodyCtrl,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.charcoal,
                foregroundColor: Colors.white,
              ),
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (saved == true && bodyCtrl.text.trim().isNotEmpty && onEdit != null) {
        final updated = await onEdit!(titleCtrl.text, bodyCtrl.text);
        if (updated != null && context.mounted) {
          Navigator.of(context).pop();
        }
      }
    } finally {
      titleCtrl.dispose();
      bodyCtrl.dispose();
    }
  }
}

class _GhostedCircleButton extends StatelessWidget {
  const _GhostedCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: AppColors.charcoal, size: 20),
      ),
    );
  }
}

/// Renders an airy journal paragraph with a subtle editorial drop-cap when the
/// body is long enough to read like a story entry.
class _EditorialBodyText extends StatelessWidget {
  const _EditorialBodyText({required this.body});
  final String body;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final trimmed = body.trim();
    final bodyStyle = textTheme.bodyLarge?.copyWith(
      fontSize: 16.5,
      height: 1.72,
      color: const Color(0xFF2D2930),
    );

    if (trimmed.length < 48) {
      return Text(trimmed, style: bodyStyle);
    }

    final firstChar = trimmed[0];
    final rest = trimmed.substring(1);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 10, top: 2),
          child: Text(
            firstChar,
            style: textTheme.displayLarge?.copyWith(
              fontSize: 44,
              height: 0.92,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
            ),
          ),
        ),
        Expanded(child: Text(rest, style: bodyStyle)),
      ],
    );
  }
}

class _DetailBackdropPainter extends CustomPainter {
  const _DetailBackdropPainter({required this.variant});
  final int variant;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = Colors.white.withValues(alpha: 0.14);
    final stroke = Paint()
      ..color = Colors.white.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    switch (variant) {
      case 0:
        final c = Offset(size.width * 0.84, size.height * 0.72);
        canvas
          ..drawCircle(c, size.height * 0.56, fill)
          ..drawCircle(c, size.height * 0.36, stroke)
          ..drawCircle(c, size.height * 0.78, stroke);
      case 1:
        canvas
          ..drawCircle(
            Offset(size.width * 0.76, size.height * 0.42),
            size.height * 0.24,
            fill,
          )
          ..drawCircle(
            Offset(size.width * 0.18, size.height * 0.8),
            size.height * 0.38,
            stroke,
          );
      case 2:
        final p = Path()
          ..moveTo(0, size.height * 0.72)
          ..quadraticBezierTo(
            size.width * 0.45,
            size.height * 0.38,
            size.width,
            size.height * 0.74,
          )
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close();
        canvas.drawPath(p, fill);
      default:
        canvas
          ..drawOval(
            Rect.fromCenter(
              center: Offset(size.width * 0.78, size.height * 0.65),
              width: size.width * 0.62,
              height: size.height * 0.7,
            ),
            fill,
          )
          ..drawArc(
            Rect.fromCircle(
              center: Offset(size.width * 0.16, size.height * 0.36),
              radius: size.height * 0.45,
            ),
            0.1,
            2.3,
            false,
            stroke,
          );
    }
  }

  @override
  bool shouldRepaint(covariant _DetailBackdropPainter oldDelegate) =>
      oldDelegate.variant != variant;
}
