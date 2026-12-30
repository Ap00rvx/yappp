import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/failure_message_mapper.dart';
import '../../../../shared/enums/message_status.dart';
import '../../domain/entities/message.dart';
import '../bloc/messaging_bloc.dart';

/// Calm pastel 1:1 chat screen with optimistic delivery states & quick reactions.
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.title,
    required this.currentUserId,
  });

  final String title;
  final String currentUserId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _composerController = TextEditingController();
  static const _quickReactions = ['🤍', '✨', '😄', '🔥', '🌿'];

  @override
  void initState() {
    super.initState();
    context.read<MessagingBloc>().add(const MessagesLoadRequested());
  }

  @override
  void dispose() {
    _composerController.dispose();
    super.dispose();
  }

  void _send() {
    final text = _composerController.text.trim();
    if (text.isEmpty) return;
    _composerController.clear();
    context.read<MessagingBloc>().add(MessageSendRequested(text));
  }

  void _showReactions(Message message) {
    unawaitedSheet(
      context,
      message,
      (emoji) => context.read<MessagingBloc>().add(
        MessageReactionToggled(messageId: message.id, emoji: emoji),
      ),
    );
  }

  void unawaitedSheet(
    BuildContext context,
    Message message,
    ValueChanged<String> onPick,
  ) {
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final emoji in _quickReactions)
                  InkWell(
                    borderRadius: AppRadii.borderPill,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      onPick(emoji);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: Text(emoji, style: const TextStyle(fontSize: 28)),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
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
              decoration: BoxDecoration(gradient: AppColors.chatAmbientGlow),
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
                            left: AppSpacing.lg,
                            bottom: 4,
                          ),
                          child: Text(
                            'Typing…',
                            style: textTheme.labelSmall?.copyWith(
                              color: AppColors.primaryBright,
                            ),
                          ),
                        );
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.xs,
                        AppSpacing.md,
                        AppSpacing.sm,
                      ),
                      child: Row(
                        children: [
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
                                    color: AppColors.primaryBright,
                                    width: 1.4,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          IconButton.filled(
                            onPressed: _send,
                            style: IconButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.primaryInk,
                              minimumSize: const Size(48, 48),
                            ),
                            icon: const Icon(Icons.arrow_upward_rounded),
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
    final bubbleColor = isMine
        ? AppColors.primary.withValues(alpha: 0.24)
        : AppColors.incomingBubble;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: isMine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onLongPress: onLongPress,
            child: Container(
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
                border: isMine
                    ? Border.all(
                        color: AppColors.primary.withValues(alpha: 0.35),
                      )
                    : null,
              ),
              child: Text(
                message.isDeleted ? 'Message deleted' : message.body,
                style: textTheme.bodyLarge?.copyWith(
                  color: message.isDeleted
                      ? AppColors.textMuted
                      : AppColors.textPrimary,
                  fontStyle: message.isDeleted
                      ? FontStyle.italic
                      : FontStyle.normal,
                ),
              ),
            ),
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
                      decoration: const BoxDecoration(
                        color: AppColors.surfaceOverlay,
                        borderRadius: AppRadii.borderPill,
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
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    switch (message.status) {
                      MessageStatus.sending => 'Sending…',
                      MessageStatus.sent => 'Sent',
                      MessageStatus.delivered => 'Delivered',
                      MessageStatus.read => 'Read',
                      MessageStatus.failed => 'Failed',
                    },
                    style: textTheme.labelSmall?.copyWith(
                      color: message.status == MessageStatus.failed
                          ? AppColors.danger
                          : AppColors.textMuted,
                    ),
                  ),
                  if (onRetry != null) ...[
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: onRetry,
                      child: Text(
                        'Retry',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.primaryBright,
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
}
