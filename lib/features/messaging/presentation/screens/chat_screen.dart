import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../bootstrap/dependency_injection.dart';
import '../../../../core/errors/failure_message_mapper.dart';
import '../../../../core/networking/request_manager/request_result.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../shared/components/voice_note_player.dart';
import '../../../../shared/enums/message_status.dart';
import '../../../media/data/media_service.dart';
import '../../../media/data/voice_note_service.dart';
import '../../domain/entities/message.dart';
import '../bloc/messaging_bloc.dart';

/// Calm pastel 1:1 chat screen with text, compressed photos, voice notes,
/// optimistic delivery states, and quick reactions.
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.title,
    required this.currentUserId,
  });

  final String conversationId;
  final String title;
  final String currentUserId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _composerController = TextEditingController();
  static const _quickReactions = ['🤍', '✨', '😄', '🔥', '🌿'];

  bool _isUploadingMedia = false;
  bool _isRecording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;

  @override
  void initState() {
    super.initState();
    context.read<MessagingBloc>().add(const MessagesLoadRequested());
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _composerController.dispose();
    super.dispose();
  }

  void _send() {
    final text = _composerController.text.trim();
    if (text.isEmpty) return;
    _composerController.clear();
    context.read<MessagingBloc>()
      ..add(const MessagingTypingChanged(false))
      ..add(MessageSendRequested(text));
  }

  Future<void> _sendPhoto() async {
    if (_isUploadingMedia || !sl.isRegistered<MediaService>()) return;
    final media = await sl<MediaService>().pickImage();
    if (media == null || !mounted) return;

    final clientId = sl<IdGenerator>().nextId();
    setState(() => _isUploadingMedia = true);
    final upload = await sl<MediaService>().uploadChatImage(
      conversationId: widget.conversationId,
      clientMessageId: clientId,
      media: media,
    );
    if (!mounted) return;
    setState(() => _isUploadingMedia = false);

    switch (upload) {
      case RequestSuccess(:final data):
        context.read<MessagingBloc>().add(
          MessageSendRequested(
            'Photo',
            clientMessageId: clientId,
            type: 'image',
            metadata: {'storage_path': data},
          ),
        );
      case RequestFailure(:final failure):
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(FailureMessageMapper.toUserMessage(failure))),
        );
      case RequestCancelled():
        break;
    }
  }

  Future<void> _toggleVoiceRecord() async {
    if (!sl.isRegistered<VoiceNoteService>()) return;
    final voice = sl<VoiceNoteService>();

    if (_isRecording) {
      _recordTimer?.cancel();
      final note = await voice.stopRecording();
      if (!mounted) return;
      setState(() => _isRecording = false);
      if (note == null) return;

      final clientId = sl<IdGenerator>().nextId();
      setState(() => _isUploadingMedia = true);
      final upload = await voice.uploadChatVoiceNote(
        conversationId: widget.conversationId,
        clientMessageId: clientId,
        note: note,
      );
      if (!mounted) return;
      setState(() => _isUploadingMedia = false);

      switch (upload) {
        case RequestSuccess(:final data):
          context.read<MessagingBloc>().add(
            MessageSendRequested(
              'Voice note',
              clientMessageId: clientId,
              type: 'audio',
              metadata: {
                'storage_path': data,
                'duration_seconds': note.durationSeconds,
              },
            ),
          );
        case RequestFailure(:final failure):
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(FailureMessageMapper.toUserMessage(failure)),
            ),
          );
        case RequestCancelled():
          break;
      }
      return;
    }

    final started = await voice.startRecording();
    if (!mounted) return;
    if (!started) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Microphone permission is required.')),
      );
      return;
    }

    setState(() {
      _isRecording = true;
      _recordSeconds = 0;
    });
    _recordTimer?.cancel();
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _recordSeconds++);
    });
  }

  void _showReactions(Message message) {
    final isMine = message.senderId == widget.currentUserId;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.xl)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    for (final emoji in _quickReactions)
                      InkWell(
                        borderRadius: AppRadii.borderPill,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          context.read<MessagingBloc>().add(
                            MessageReactionToggled(
                              messageId: message.id,
                              emoji: emoji,
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Text(
                            emoji,
                            style: const TextStyle(fontSize: 28),
                          ),
                        ),
                      ),
                  ],
                ),
                if (isMine && !message.isDeleted) ...[
                  const Divider(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      if (message.type == 'text')
                        TextButton.icon(
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            unawaited(_showEditMessageDialog(message));
                          },
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Edit'),
                        ),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          context.read<MessagingBloc>().add(
                            MessageDeleteRequested(message.id),
                          );
                        },
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: AppColors.danger,
                        ),
                        label: const Text(
                          'Delete',
                          style: TextStyle(color: AppColors.danger),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showEditMessageDialog(Message message) async {
    final controller = TextEditingController(text: message.body);
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Edit message'),
          content: TextField(
            controller: controller,
            minLines: 1,
            maxLines: 4,
            autofocus: true,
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
      if (saved == true && controller.text.trim().isNotEmpty && mounted) {
        context.read<MessagingBloc>().add(
          MessageEditRequested(
            messageId: message.id,
            body: controller.text.trim(),
          ),
        );
      }
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: AppColors.canvasGradient),
            ),
          ),
          Column(
            children: [
              Expanded(
                child: BlocConsumer<MessagingBloc, MessagingState>(
                  listener: (context, state) {
                    if (state.failure != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            FailureMessageMapper.toUserMessage(state.failure!),
                          ),
                        ),
                      );
                    }
                  },
                  builder: (context, state) {
                    if (state.isLoading && state.messages.isEmpty) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (state.messages.isEmpty) {
                      return Center(
                        child: Text(
                          'Say something warm to start this thread.',
                          style: textTheme.bodyMedium,
                        ),
                      );
                    }

                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      itemCount: state.messages.length,
                      itemBuilder: (context, index) {
                        final message = state.messages[index];
                        final isMine = message.senderId == widget.currentUserId;
                        return _MessageBubble(
                          message: message,
                          isMine: isMine,
                          onLongPress: () => _showReactions(message),
                          onRetry: message.status == MessageStatus.failed
                              ? () => context.read<MessagingBloc>().add(
                                  MessageRetryRequested(
                                    message.clientMessageId,
                                  ),
                                )
                              : null,
                        );
                      },
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BlocBuilder<MessagingBloc, MessagingState>(
                      buildWhen: (prev, next) =>
                          prev.someoneIsTyping != next.someoneIsTyping,
                      builder: (context, state) {
                        if (!state.someoneIsTyping) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(
                            left: AppSpacing.md,
                            bottom: 6,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceElevated.withValues(
                                alpha: 0.82,
                              ),
                              borderRadius: AppRadii.borderPill,
                              border: Border.all(
                                color: AppColors.primary.withValues(
                                  alpha: 0.38,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const _TypingDots(),
                                const SizedBox(width: 6),
                                Text(
                                  'typing',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    if (_isRecording)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          0,
                          AppSpacing.md,
                          AppSpacing.xs,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: const BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: AppRadii.borderPill,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.graphic_eq_rounded,
                                color: AppColors.danger,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Recording… 0:${_recordSeconds.toString().padLeft(2, '0')}',
                                style: textTheme.labelLarge?.copyWith(
                                  fontSize: 13,
                                ),
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: _toggleVoiceRecord,
                                child: const Text('Send'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.sm,
                        AppSpacing.xs,
                        AppSpacing.md,
                        AppSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Send photo',
                            onPressed: _isUploadingMedia ? null : _sendPhoto,
                            icon: const Icon(
                              Icons.photo_library_outlined,
                              color: AppColors.primary,
                            ),
                          ),
                          IconButton(
                            tooltip: _isRecording
                                ? 'Stop & send voice note'
                                : 'Record voice note',
                            onPressed: _isUploadingMedia
                                ? null
                                : _toggleVoiceRecord,
                            icon: Icon(
                              _isRecording
                                  ? Icons.stop_circle_outlined
                                  : Icons.mic_none_rounded,
                              color: _isRecording
                                  ? AppColors.danger
                                  : AppColors.primary,
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _composerController,
                              textInputAction: TextInputAction.send,
                              onChanged: (value) =>
                                  context.read<MessagingBloc>().add(
                                    MessagingTypingChanged(
                                      value.trim().isNotEmpty,
                                    ),
                                  ),
                              onSubmitted: (_) => _send(),
                              decoration: const InputDecoration(
                                hintText: 'Write a note…',
                                border: OutlineInputBorder(
                                  borderRadius: AppRadii.borderPill,
                                  borderSide: BorderSide(
                                    color: AppColors.borderSubtle,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: AppRadii.borderPill,
                                  borderSide: BorderSide(
                                    color: AppColors.borderSubtle,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: AppRadii.borderPill,
                                  borderSide: BorderSide(
                                    color: AppColors.primary,
                                    width: 1.4,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          IconButton.filled(
                            onPressed: _isUploadingMedia ? null : _send,
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(48, 48),
                            ),
                            icon: _isUploadingMedia
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.arrow_upward_rounded),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.onLongPress,
    this.onRetry,
  });

  final Message message;
  final bool isMine;
  final VoidCallback onLongPress;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bubbleColor = isMine ? AppColors.charcoal : AppColors.incomingBubble;
    final fgColor = isMine ? Colors.white : AppColors.textPrimary;
    final storagePath = message.metadata['storage_path'] as String?;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: isMine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onLongPress: onLongPress,
            child: _buildContent(textTheme, bubbleColor, fgColor, storagePath),
          ),
          if (message.reactions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 4,
                children: [
                  for (final entry in message.reactions.entries)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated.withValues(
                          alpha: 0.85,
                        ),
                        borderRadius: AppRadii.borderPill,
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        '${entry.key} ${entry.value}',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (isMine)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message.editedAt != null && !message.isDeleted) ...[
                    Text(
                      'Edited · ',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                  Icon(
                    switch (message.status) {
                      MessageStatus.sending => Icons.schedule_rounded,
                      MessageStatus.sent => Icons.done_rounded,
                      MessageStatus.delivered => Icons.done_all_rounded,
                      MessageStatus.read => Icons.done_all_rounded,
                      MessageStatus.failed => Icons.error_outline_rounded,
                    },
                    size: 14,
                    color: switch (message.status) {
                      MessageStatus.read => AppColors.primaryBright,
                      MessageStatus.failed => AppColors.danger,
                      _ => AppColors.textMuted,
                    },
                  ),
                  const SizedBox(width: 4),
                  Text(
                    switch (message.status) {
                      MessageStatus.sending => 'Sending',
                      MessageStatus.sent => 'Sent',
                      MessageStatus.delivered => 'Delivered',
                      MessageStatus.read => 'Seen',
                      MessageStatus.failed => 'Failed',
                    },
                    style: textTheme.labelSmall?.copyWith(
                      color: switch (message.status) {
                        MessageStatus.read => AppColors.primaryBright,
                        MessageStatus.failed => AppColors.danger,
                        _ => AppColors.textMuted,
                      },
                    ),
                  ),
                  if (onRetry != null) ...[
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: onRetry,
                      child: Text(
                        'Retry',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildContent(
    TextTheme textTheme,
    Color bubbleColor,
    Color fgColor,
    String? storagePath,
  ) {
    if (!message.isDeleted &&
        message.type == 'image' &&
        storagePath != null &&
        sl.isRegistered<MediaService>()) {
      return _SignedChatImage(storagePath: storagePath);
    }

    if (!message.isDeleted &&
        message.type == 'audio' &&
        storagePath != null &&
        sl.isRegistered<MediaService>()) {
      final secs = (message.metadata['duration_seconds'] as num?)?.toInt() ?? 0;
      return SizedBox(
        width: 240,
        child: _SignedVoiceMessage(
          storagePath: storagePath,
          durationSeconds: secs,
        ),
      );
    }

    return Container(
      constraints: const BoxConstraints(maxWidth: 290),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bubbleColor,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(isMine ? 18 : 6),
          bottomRight: Radius.circular(isMine ? 6 : 18),
        ),
        boxShadow: isMine
            ? null
            : [
                BoxShadow(
                  color: AppColors.charcoal.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Text(
        message.isDeleted ? 'Message deleted' : message.body,
        style: textTheme.bodyLarge?.copyWith(
          color: message.isDeleted ? AppColors.textMuted : fgColor,
          fontStyle: message.isDeleted ? FontStyle.italic : FontStyle.normal,
        ),
      ),
    );
  }
}

class _SignedChatImage extends StatefulWidget {
  const _SignedChatImage({required this.storagePath});
  final String storagePath;

  @override
  State<_SignedChatImage> createState() => _SignedChatImageState();
}

class _SignedChatImageState extends State<_SignedChatImage> {
  String? _url;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final result = await sl<MediaService>().getChatMediaUrl(widget.storagePath);
    if (mounted && result is RequestSuccess<String>) {
      setState(() => _url = result.data);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadii.borderLg,
      child: Container(
        width: 220,
        height: 220,
        color: AppColors.surfaceOverlay,
        child: _url == null
            ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
            : Image.network(
                _url!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const Center(child: Icon(Icons.broken_image_outlined)),
              ),
      ),
    );
  }
}

class _SignedVoiceMessage extends StatefulWidget {
  const _SignedVoiceMessage({
    required this.storagePath,
    required this.durationSeconds,
  });

  final String storagePath;
  final int durationSeconds;

  @override
  State<_SignedVoiceMessage> createState() => _SignedVoiceMessageState();
}

class _SignedVoiceMessageState extends State<_SignedVoiceMessage> {
  String? _url;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final result = await sl<MediaService>().getChatMediaUrl(widget.storagePath);
    if (mounted && result is RequestSuccess<String>) {
      setState(() => _url = result.data);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_url == null) {
      return const SizedBox(
        height: 50,
        child: Center(child: LinearProgressIndicator()),
      );
    }
    return VoiceNotePlayer(
      audioUrl: _url,
      durationSeconds: widget.durationSeconds,
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            final phase = (_controller.value - index * 0.2) % 1.0;
            final opacity = phase < 0.5 ? 0.35 + phase : 1.35 - phase;
            return Container(
              width: 5,
              height: 5,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(
                  alpha: opacity.clamp(0.25, 1.0),
                ),
                shape: BoxShape.circle,
              ),
            );
          }),
        );
      },
    );
  }
}
