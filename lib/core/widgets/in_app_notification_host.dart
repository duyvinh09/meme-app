import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:provider/provider.dart';

import '../routes/app_routes.dart';
import '../routes/route_names.dart';
import '../services/app_icon_service.dart';
import '../services/in_app_notification_service.dart';
import '../../features/feed/controllers/feed_controller.dart';
import '../../features/profile/widgets/avatar_with_frame.dart';
import 'post_publishing_banner.dart';

class InAppNotificationHost extends StatefulWidget {
  final Widget child;

  const InAppNotificationHost({
    super.key,
    required this.child,
  });

  @override
  State<InAppNotificationHost> createState() => _InAppNotificationHostState();
}

class _InAppNotificationHostState extends State<InAppNotificationHost>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;
  Timer? _autoDismissTimer;
  InAppNotificationItem? _activeItem;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    ));

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );

    InAppNotificationService.instance.addListener(_handleNotificationChange);
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    InAppNotificationService.instance.removeListener(_handleNotificationChange);
    _animController.dispose();
    super.dispose();
  }

  void _handleNotificationChange() {
    final newItem = InAppNotificationService.instance.currentNotification;
    if (newItem != null) {
      _autoDismissTimer?.cancel();
      setState(() {
        _activeItem = newItem;
      });

      HapticFeedback.mediumImpact();
      _animController.forward(from: 0.0);

      _autoDismissTimer =
          Timer(const Duration(seconds: 4, milliseconds: 500), () {
        _dismiss();
      });
    } else {
      _dismiss();
    }
  }

  void _dismiss() {
    _autoDismissTimer?.cancel();
    if (_animController.isAnimating || _animController.value > 0) {
      _animController.reverse().then((_) {
        if (mounted) {
          setState(() {
            _activeItem = null;
          });
          InAppNotificationService.instance.dismiss();
        }
      });
    }
  }

  void _handleTap() {
    final item = _activeItem;
    _dismiss();

    if (item != null) {
      HapticFeedback.lightImpact();
      if (item.type == 'friend_request') {
        AppRoutes.navigatorKey.currentState?.pushNamed(
          RouteNames.friendRequests,
        );
      } else if (item.type == 'mention') {
        if (item.postId != null && item.postId!.isNotEmpty) {
          final navContext = AppRoutes.navigatorKey.currentContext;
          if (navContext != null) {
            navContext.read<FeedController>().setTargetPostId(item.postId);
          }
        }
        AppRoutes.navigatorKey.currentState?.pushNamedAndRemoveUntil(
          RouteNames.mainShell,
          (route) => false,
          arguments: {
            'initialIndex': 2,
            'targetPostId': item.postId,
          },
        );
      } else if (item.type == 'birthday') {
        AppRoutes.navigatorKey.currentState?.pushNamed(
          RouteNames.calendar,
        );
      } else if (item.type == 'rewind') {
        final period = item.postId == 'thisMonth' ? 'thisMonth' : 'thisWeek';
        AppRoutes.navigatorKey.currentState?.pushNamed(
          RouteNames.rewind,
          arguments: {'period': period},
        );
      } else if (item.type == 'group_transaction' ||
          item.isGroup ||
          (item.groupId != null && item.groupId!.isNotEmpty)) {
        final gId = item.groupId ?? '';
        if (gId.isNotEmpty) {
          AppRoutes.navigatorKey.currentState?.pushNamed(
            RouteNames.groupChatConversation,
            arguments: {
              'groupId': gId,
              'groupName': item.groupName ?? 'Nhóm',
            },
          );
        }
      } else {
        AppRoutes.navigatorKey.currentState?.pushNamed(
          RouteNames.chatConversation,
          arguments: {
            'friend': item.sender,
          },
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final locale = Localizations.maybeLocaleOf(context);
    final isEn = locale?.languageCode.toLowerCase() == 'en';

    return Stack(
      children: [
        widget.child,

        if (_activeItem != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: SlideTransition(
                  position: _slideAnimation,
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: Dismissible(
                      key: Key('in_app_notif_${_activeItem!.id}'),
                      direction: DismissDirection.up,
                      onDismissed: (_) => _dismiss(),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _handleTap,
                        child: Material(
                          color: Colors.transparent,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E2028)
                                      .withValues(alpha: 0.96)
                                  : Colors.white.withValues(alpha: 0.97),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.14)
                                    : Colors.black.withValues(alpha: 0.08),
                                width: 1.1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(
                                    alpha: isDark ? 0.45 : 0.16,
                                  ),
                                  blurRadius: 24,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                // Avatar
                                if (_activeItem!.sender.avatarUrl.isNotEmpty)
                                  AvatarWithFrame(
                                    accountId: _activeItem!.sender.uid,
                                    name: _activeItem!.sender.name,
                                    avatarUrl: _activeItem!.sender.avatarUrl,
                                    frameId: _activeItem!.sender.avatarFrame,
                                    size: 42,
                                  )
                                else if (_activeItem!.type == 'birthday')
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFFFF758C),
                                          Color(0xFFFF7EB3)
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFFFF758C)
                                              .withValues(alpha: 0.35),
                                          blurRadius: 10,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: const Center(
                                      child: Text(
                                        '🎂',
                                        style: TextStyle(fontSize: 22),
                                      ),
                                    ),
                                  )
                                else if (_activeItem!.type == 'rewind' ||
                                    _activeItem!.sender.uid == 'system' ||
                                    _activeItem!.sender.username == 'Rewind' ||
                                    _activeItem!.sender.name == 'Meme Rewind' ||
                                    _activeItem!.sender.name
                                        .toLowerCase()
                                        .contains('meme'))
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF8B5CF6)
                                              .withValues(alpha: 0.3),
                                          blurRadius: 10,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.asset(
                                        AppIconService.currentIconAsset,
                                        width: 42,
                                        height: 42,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: 42,
                                          height: 42,
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            gradient: const LinearGradient(
                                              colors: [
                                                Color(0xFF8B5CF6),
                                                Color(0xFFEC4899)
                                              ],
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.movie_filter_rounded,
                                            color: Colors.white,
                                            size: 22,
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isDark
                                          ? const Color(0xFF374151)
                                          : const Color(0xFFE5E7EB),
                                    ),
                                    child: Center(
                                      child: AvatarInitials(
                                        _activeItem!.sender.name,
                                        accountId: _activeItem!.sender.uid,
                                        style: TextStyle(
                                          color: isDark
                                              ? Colors.white
                                              : const Color(0xFF111827),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                const SizedBox(width: 12),

                                // Sender Name & Message preview
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              _activeItem!.isGroup &&
                                                      _activeItem!.groupName !=
                                                          null &&
                                                      _activeItem!
                                                          .groupName!.isNotEmpty
                                                  ? '${_activeItem!.sender.name.isNotEmpty ? _activeItem!.sender.name : (isEn ? "Member" : "Thành viên")} • ${_activeItem!.groupName}'
                                                  : (_activeItem!.sender.name
                                                          .isNotEmpty
                                                      ? _activeItem!.sender.name
                                                      : (isEn
                                                          ? 'New message'
                                                          : 'Tin nhắn mới')),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: isDark
                                                    ? Colors.white
                                                    : const Color(0xFF111827),
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -0.2,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            isEn ? 'just now' : 'vừa xong',
                                            style: TextStyle(
                                              color: isDark
                                                  ? Colors.white54
                                                  : Colors.black45,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      _buildMessageSubtitle(isDark, isEn),
                                    ],
                                  ),
                                ),

                                // Post thumbnail if replying to post
                                if (_activeItem!.postImageUrl != null &&
                                    _activeItem!.postImageUrl!.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(
                                      _activeItem!.postImageUrl!,
                                      width: 38,
                                      height: 38,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          const SizedBox.shrink(),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // Bottom Post Publishing Banner (Đang đăng... / Đã đăng)
        const PostPublishingBannerHost(),
      ],
    );
  }

  Widget _buildMessageSubtitle(bool isDark, bool isEn) {
    final subtextColor = isDark ? Colors.white70 : const Color(0xFF4B5563);
    final item = _activeItem!;

    if (item.type == 'friend_request') {
      return Row(
        children: [
          const Icon(
            Icons.person_add_rounded,
            size: 14,
            color: Color(0xFF3B82F6),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              isEn
                  ? 'Sent you a friend request! 👋'
                  : 'Đã gửi cho bạn lời mời kết bạn! 👋',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color:
                    isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    }

    if (item.type == 'friend_accepted') {
      return Row(
        children: [
          const Icon(
            Icons.celebration_rounded,
            size: 14,
            color: Color(0xFFFFB800),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              isEn
                  ? 'Accepted your friend request! 🎉'
                  : 'Đã chấp nhận lời mời kết bạn! 🎉',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color:
                    isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    }

    if (item.type == 'post_reply') {
      return Row(
        children: [
          const Icon(
            Icons.reply_rounded,
            size: 14,
            color: Color(0xFFFFB800),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              isEn
                  ? 'Replied to post: ${item.messageText}'
                  : 'Đã trả lời bài viết: ${item.messageText}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: subtextColor,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      );
    }

    if (item.type == 'message_reaction') {
      return Row(
        children: [
          Text(
            item.reactionEmoji ?? '❤️',
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              isEn
                  ? 'Reacted to your message'
                  : 'Đã bày tỏ cảm xúc về tin nhắn của bạn',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: subtextColor,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      );
    }

    if (item.type == 'reaction') {
      return Text(
        isEn
            ? 'Reacted: ${item.reactionEmoji ?? item.messageText}'
            : 'Đã thả cảm xúc: ${item.reactionEmoji ?? item.messageText}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: subtextColor,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      );
    }

    if (item.type == 'mention') {
      return Row(
        children: [
          const Icon(
            Icons.alternate_email_rounded,
            size: 14,
            color: Color(0xFF10B981),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              isEn
                  ? 'Mentioned you in a post'
                  : 'Đã nhắc đến bạn trong một bài viết',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color:
                    isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    }

    if (item.type == 'rewind') {
      return Row(
        children: [
          const Icon(
            Icons.movie_filter_rounded,
            size: 14,
            color: Color(0xFF8B5CF6),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              item.messageText.isNotEmpty
                  ? item.messageText
                  : (isEn
                      ? 'Watch your Rewind highlight!'
                      : 'Xem lại thước phim chi tiêu của bạn!'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color:
                    isDark ? const Color(0xFFA78BFA) : const Color(0xFF7C3AED),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    }

    if (item.type == 'group_transaction') {
      return Row(
        children: [
          const Icon(
            Icons.account_balance_wallet_rounded,
            size: 14,
            color: Color(0xFF10B981),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              item.messageText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: subtextColor,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      );
    }

    return Text(
      item.messageText.isNotEmpty
          ? item.messageText
          : (isEn ? 'Sent a message' : 'Đã gửi một tin nhắn'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: subtextColor,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
    );
  }
}
