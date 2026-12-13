import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/widgets/app_back_button.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_durations.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/localization_extension.dart';
import '../../../core/routes/route_names.dart';
import '../../../core/utils/budget_name_localizer.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../data/models/post_reaction_model.dart';
import '../../../data/models/transaction_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../../data/repositories/user_repository.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../capture/widgets/edit_transaction_sheet.dart';
import '../../capture/widgets/transaction_moment_image.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../profile/widgets/avatar_with_frame.dart';
import '../../chat/controllers/chat_controller.dart';
import '../widgets/reaction_flying_animator.dart';
import '../widgets/feed_reaction_input_bar.dart';
import '../widgets/feed_media_zoom.dart';
import '../widgets/post_activity_bar.dart';
import '../widgets/new_post_floating_banner.dart';
import '../controllers/feed_controller.dart';
import '../../../core/services/video_cache_service.dart';
import '../../../core/services/failed_post_service.dart';
import '../../../core/services/post_publishing_service.dart';

class FeedScreen extends StatefulWidget {
  final bool isActive;

  const FeedScreen({
    super.key,
    this.isActive = true,
  });

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> with WidgetsBindingObserver {
  bool loaded = false;
  String selectedUserId = 'all';
  bool _isFilterMenuOpen = false;
  int _currentPageIndex = 0;
  String? _topPostId;
  int _newPostsCount = 0;
  int _lastScrollToTopTrigger = 0;

  final PageController _pageController = PageController();
  final GlobalKey<ReactionFlyingOverlayState> _flyingOverlayKey =
      GlobalKey<ReactionFlyingOverlayState>();

  bool _isReplyingOnFeed = false;
  bool _keyboardWasOpen = false;
  final Set<String> _viewedPostIds = {};
  final Set<String> _animatedOwnerPostIds = {};
  final Set<String> _knownReactionIds = {};
  final math.Random _random = math.Random();

  StreamSubscription<List<PostReactionModel>>? _currentPostReactionsSub;
  String? _subscribedPostId;
  String? _presentedUploadId;
  Size _screenSize = Size.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PostPublishingService.instance.addListener(_onPublishingChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<FeedController>().setFeedActive(widget.isActive);
      }
    });
  }

  @override
  void dispose() {
    PostPublishingService.instance.removeListener(_onPublishingChanged);
    WidgetsBinding.instance.removeObserver(this);
    _currentPostReactionsSub?.cancel();
    _pageController.dispose();
    try {
      context.read<FeedController>().setFeedActive(false);
    } catch (_) {}
    super.dispose();
  }

  void _onPublishingChanged() {
    if (mounted && widget.isActive) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (mounted) {
        context.read<FeedController>().setFeedActive(widget.isActive);
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (mounted) {
        context.read<FeedController>().setFeedActive(false);
      }
    }
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    final bottomInset = WidgetsBinding
        .instance.platformDispatcher.views.first.viewInsets.bottom;
    if (_isReplyingOnFeed) {
      if (bottomInset > 0) {
        _keyboardWasOpen = true;
      } else if (_keyboardWasOpen && bottomInset == 0) {
        _keyboardWasOpen = false;
        FocusScope.of(context).unfocus();
        setState(() {
          _isReplyingOnFeed = false;
        });
      }
    } else {
      _keyboardWasOpen = bottomInset > 0;
    }
  }

  @override
  void didUpdateWidget(covariant FeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      context.read<FeedController>().setFeedActive(widget.isActive);
    }
    if (oldWidget.isActive && !widget.isActive) {
      if (_isFilterMenuOpen) {
        setState(() {
          _isFilterMenuOpen = false;
        });
      }
      if (_isReplyingOnFeed) {
        setState(() {
          _isReplyingOnFeed = false;
        });
      }
    }
    if (!oldWidget.isActive && widget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !widget.isActive) return;
        final feedCtrl = context.read<FeedController>();
        final txs = feedCtrl.feedTransactions;
        if (_currentPageIndex >= 0 && _currentPageIndex < txs.length) {
          final activeTx = txs[_currentPageIndex];
          _recordViewIfNeeded(activeTx);
          final myUid = context.read<AuthController>().user?.uid;
          if (myUid != null) {
            _updateActivePostReactionSubscription(activeTx, myUid);
          }
        }
      });
    }
  }

  void _recordViewIfNeeded(TransactionModel tx) {
    if (!widget.isActive) return;
    final authUser = context.read<AuthController>().user;
    final myUid = authUser?.uid;

    if (myUid == null) return;

    if (tx.userId != myUid) {
      if (!_viewedPostIds.contains(tx.id)) {
        _viewedPostIds.add(tx.id);

        final profile = context.read<ProfileController>().user;
        final myName = (profile?.name.trim().isNotEmpty == true)
            ? profile!.name.trim()
            : (profile?.username.trim().isNotEmpty == true
                ? profile!.username.trim()
                : (authUser?.displayName?.trim().isNotEmpty == true
                    ? authUser!.displayName!.trim()
                    : 'Bạn'));
        final myAvatar = profile?.avatarUrl ?? '';
        final myFrame = profile?.avatarFrame ?? 'default';

        context.read<ChatController>().recordPostView(
              postId: tx.id,
              userId: myUid,
              userName: myName,
              userAvatar: myAvatar,
              userFrame: myFrame,
            );
      }
    }
  }

  void _preloadUpcomingVideos(
      List<TransactionModel> transactions, int currentIndex) {
    if (transactions.isEmpty) return;
    final urlsToPreload = <String>[];
    for (int offset = -1; offset <= 2; offset++) {
      final targetIndex = currentIndex + offset;
      if (targetIndex >= 0 && targetIndex < transactions.length) {
        final tx = transactions[targetIndex];
        if (tx.isVideo && tx.playableVideoUrl.isNotEmpty) {
          urlsToPreload.add(tx.playableVideoUrl);
        }
      }
    }
    if (urlsToPreload.isNotEmpty) {
      VideoCacheService.instance.preloadBatch(urlsToPreload);
    }
  }

  void _updateActivePostReactionSubscription(
      TransactionModel? currentTx, String myUid) {
    if (currentTx == null || currentTx.userId != myUid) {
      _currentPostReactionsSub?.cancel();
      _currentPostReactionsSub = null;
      _subscribedPostId = null;
      return;
    }

    if (_subscribedPostId == currentTx.id) return;
    _subscribedPostId = currentTx.id;

    _currentPostReactionsSub?.cancel();
    final bool isFirstViewOfThisPost =
        !_animatedOwnerPostIds.contains(currentTx.id);

    _currentPostReactionsSub = context
        .read<ChatController>()
        .postReactionsStream(currentTx.id)
        .listen((reactions) {
      if (!mounted || reactions.isEmpty) return;

      final screenSize = _screenSize;

      if (isFirstViewOfThisPost &&
          !_animatedOwnerPostIds.contains(currentTx.id)) {
        _animatedOwnerPostIds.add(currentTx.id);

        for (final r in reactions) {
          _knownReactionIds.add(r.id);
        }

        // Animate up to the 3 most recent unique emojis falling down
        final recentEmojis =
            reactions.reversed.map((r) => r.emoji).toSet().take(3).toList();
        for (int i = 0; i < recentEmojis.length; i++) {
          Future.delayed(Duration(milliseconds: 200 + i * 350), () {
            if (mounted) {
              _flyingOverlayKey.currentState?.triggerReaction(
                recentEmojis[i],
                originOffset: Offset(screenSize.width / 2 + (i - 1) * 45, 75),
                isFalling: true,
                particleCount: 12,
              );
            }
          });
        }
      } else {
        // Real-time reactions arriving while user is looking at their post
        final newReactions =
            reactions.where((r) => !_knownReactionIds.contains(r.id)).toList();
        for (final r in newReactions) {
          _knownReactionIds.add(r.id);
          _flyingOverlayKey.currentState?.triggerReaction(
            r.emoji,
            originOffset: Offset(
                screenSize.width / 2 + (_random.nextDouble() - 0.5) * 80, 75),
            isFalling: true,
            particleCount: 14,
          );
        }
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _screenSize = MediaQuery.sizeOf(context);

    if (!loaded) {
      final uid = context.read<AuthController>().user?.uid;

      if (uid != null) {
        context.read<FeedController>().load(uid);
      }

      loaded = true;
    }
  }

  Future<void> _openGallery({
    required BuildContext context,
    required List<TransactionModel> transactions,
    required _FeedPalette palette,
  }) async {
    if (_isFilterMenuOpen) {
      setState(() {
        _isFilterMenuOpen = false;
      });
    }

    final selectedIndex = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => _FeedGalleryScreen(
          transactions: transactions,
          palette: palette,
        ),
      ),
    );

    if (mounted && _isFilterMenuOpen) {
      setState(() {
        _isFilterMenuOpen = false;
      });
    }

    if (selectedIndex != null && _pageController.hasClients) {
      _pageController.jumpToPage(selectedIndex);
    }
  }

  void _changeFilter(String value) {
    setState(() {
      selectedUserId = value;
      _currentPageIndex = 0;
      _newPostsCount = 0;
      _topPostId = null;
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    _screenSize = MediaQuery.sizeOf(context);
    final feed = context.watch<FeedController>();
    final auth = context.read<AuthController>();
    final myUid = auth.user?.uid;
    final palette = _FeedPalette.of(context);

    if (myUid == null) {
      return Scaffold(
        backgroundColor: palette.background,
        body: Center(
          child: Text(context.l10n.noUser),
        ),
      );
    }

    return Scaffold(
      backgroundColor: palette.background,
      resizeToAvoidBottomInset: false,
      body: ReactionFlyingOverlay(
        key: _flyingOverlayKey,
        child: SafeArea(
          child: FutureBuilder<UserModel?>(
            future: context.read<UserRepository>().getUserProfile(myUid),
            builder: (context, myProfileSnapshot) {
              final myProfile = myProfileSnapshot.data;

              return StreamBuilder<List<String>>(
                stream: context.read<UserRepository>().streamFriendIds(myUid),
                builder: (context, friendIdSnapshot) {
                  final friendIds = friendIdSnapshot.data ?? [];

                  return StreamBuilder<List<String>>(
                    stream: context
                        .read<UserRepository>()
                        .streamCloseFriendIds(myUid),
                    builder: (context, closeFriendSnapshot) {
                      final closeFriendIds = closeFriendSnapshot.data ?? [];

                      return StreamBuilder<List<Map<String, dynamic>>>(
                        stream:
                            context.read<UserRepository>().streamGroups(myUid),
                        builder: (context, groupsSnapshot) {
                          final userGroups = groupsSnapshot.data ?? [];

                          return FutureBuilder<List<UserModel>>(
                            future: _loadFriendProfiles(context, friendIds),
                            builder: (context, friendProfileSnapshot) {
                              final friendProfiles =
                                  friendProfileSnapshot.data ?? [];

                              final validSelectableIds = <String>{
                                'all',
                                'me',
                                if (closeFriendIds.isNotEmpty) 'close_friends',
                                ...userGroups.map((g) => 'group:${g['id']}'),
                                ...friendProfiles.map((e) => e.uid),
                              };

                              if (!validSelectableIds
                                  .contains(selectedUserId)) {
                                WidgetsBinding.instance
                                    .addPostFrameCallback((_) {
                                  if (mounted) {
                                    setState(() {
                                      selectedUserId = 'all';
                                    });
                                  }
                                });
                              }

                              if (feed.scrollToTopTrigger !=
                                  _lastScrollToTopTrigger) {
                                _lastScrollToTopTrigger =
                                    feed.scrollToTopTrigger;
                                _currentPageIndex = 0;
                                _newPostsCount = 0;
                                selectedUserId = 'all';
                                _isFilterMenuOpen = false;
                                WidgetsBinding.instance
                                    .addPostFrameCallback((_) {
                                  if (mounted && _pageController.hasClients) {
                                    _pageController.jumpToPage(0);
                                  }
                                });
                                if (feed.feedTransactions.isNotEmpty) {
                                  _topPostId = feed.feedTransactions.first.id;
                                }
                              }

                              final upload = PostPublishingService
                                  .instance.uploadingTransaction;
                              final draft =
                                  upload?.userId == myUid ? upload : null;
                              final published = PostPublishingService
                                  .instance.createdTransaction;
                              final latest = draft ??
                                  (published?.userId == myUid
                                      ? published
                                      : null);
                              if (widget.isActive &&
                                  latest != null &&
                                  _presentedUploadId != latest.id) {
                                _presentedUploadId = latest.id;
                                selectedUserId = 'all';
                                final uploadIndex = draft != null
                                    ? 0
                                    : math.max(
                                        0,
                                        feed.feedTransactions.indexWhere(
                                            (tx) => tx.id == latest.id));
                                _currentPageIndex = uploadIndex;
                                _newPostsCount = 0;
                                _topPostId = draft?.id ??
                                    feed.feedTransactions.firstOrNull?.id;
                                WidgetsBinding.instance
                                    .addPostFrameCallback((_) {
                                  if (mounted &&
                                      widget.isActive &&
                                      _pageController.hasClients) {
                                    _pageController.jumpToPage(uploadIndex);
                                  }
                                });
                              }
                              final filteredTransactions = _filterTransactions(
                                allTransactions: [
                                  if (draft != null) draft,
                                  ...feed.feedTransactions
                                      .where((tx) => tx.id != draft?.id),
                                ],
                                myUid: myUid,
                                selectedUserId: selectedUserId,
                                closeFriendIds: closeFriendIds,
                              );

                              if (draft == null &&
                                  feed.isLoading &&
                                  feed.feedTransactions.isEmpty) {
                                return const Center(
                                  child: CircularProgressIndicator(),
                                );
                              }

                              if (draft == null && feed.errorMessage != null) {
                                return Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Text(
                                      context.l10n
                                          .loadFeedError(feed.errorMessage!),
                                      textAlign: TextAlign.center,
                                      style:
                                          AppTextStyles.body(context).copyWith(
                                        color: palette.textPrimary,
                                      ),
                                    ),
                                  ),
                                );
                              }

                              if (draft == null &&
                                  feed.feedTransactions.isEmpty) {
                                return _FeedEmptyState(
                                  palette: palette,
                                );
                              }

                              if (filteredTransactions.isEmpty) {
                                return _FilteredEmptyFeed(
                                  selectedUserId: selectedUserId,
                                  friendProfiles: friendProfiles,
                                  closeFriendIds: closeFriendIds,
                                  userGroups: userGroups,
                                  myProfile: myProfile,
                                  selectedUserIdValue: selectedUserId,
                                  feedTransactions: filteredTransactions,
                                  palette: palette,
                                  onSelected: _changeFilter,
                                );
                              }

                              final safeIndex = _currentPageIndex.clamp(
                                0,
                                filteredTransactions.isEmpty
                                    ? 0
                                    : filteredTransactions.length - 1,
                              );
                              final galleryTransactions = filteredTransactions
                                  .where((tx) => tx.id != draft?.id)
                                  .toList();
                              final currentTransaction =
                                  filteredTransactions.isNotEmpty
                                      ? filteredTransactions[safeIndex]
                                      : null;
                              final isCurrentPostOwner =
                                  currentTransaction != null &&
                                      currentTransaction.userId == myUid;
                              final isCurrentPostPending = draft != null &&
                                  currentTransaction?.id == draft.id;

                              // Handle jump to tagged/target post if opened via mention notification, chat, etc.
                              final targetPostId = feed.targetPostId;
                              if (targetPostId != null &&
                                  targetPostId.isNotEmpty) {
                                if (selectedUserId != 'all') {
                                  WidgetsBinding.instance
                                      .addPostFrameCallback((_) {
                                    if (mounted) {
                                      setState(() {
                                        selectedUserId = 'all';
                                      });
                                    }
                                  });
                                }
                                if (filteredTransactions.isNotEmpty) {
                                  final targetIdx =
                                      filteredTransactions.indexWhere(
                                          (tx) => tx.id == targetPostId);
                                  if (targetIdx != -1) {
                                    feed.targetPostId = null;
                                    _currentPageIndex = targetIdx;
                                    _topPostId = filteredTransactions.first.id;
                                    _newPostsCount = 0;
                                    WidgetsBinding.instance
                                        .addPostFrameCallback((_) {
                                      if (!mounted) return;
                                      if (_pageController.hasClients) {
                                        try {
                                          _pageController.jumpToPage(targetIdx);
                                        } catch (_) {}
                                      } else {
                                        Future.delayed(
                                            const Duration(milliseconds: 100),
                                            () {
                                          if (mounted &&
                                              _pageController.hasClients) {
                                            try {
                                              _pageController
                                                  .jumpToPage(targetIdx);
                                            } catch (_) {}
                                          }
                                        });
                                      }
                                    });
                                  }
                                }
                              }

                              if (filteredTransactions.isNotEmpty) {
                                final currentTopId =
                                    filteredTransactions.first.id;
                                final isTopPostMine =
                                    filteredTransactions.first.userId == myUid;

                                if (_topPostId == null) {
                                  _topPostId = currentTopId;
                                } else if (_topPostId != currentTopId &&
                                    (feed.targetPostId == null ||
                                        feed.targetPostId!.isEmpty)) {
                                  if (isTopPostMine) {
                                    // When user uploads a post themselves, do NOT show popup,
                                    // update top post and immediately jump to page 0 to show it
                                    _topPostId = currentTopId;
                                    WidgetsBinding.instance
                                        .addPostFrameCallback((_) {
                                      if (mounted) {
                                        if (_newPostsCount != 0) {
                                          setState(() {
                                            _newPostsCount = 0;
                                          });
                                        }
                                        if (_currentPageIndex != 0 &&
                                            _pageController.hasClients) {
                                          _pageController.jumpToPage(0);
                                          setState(() {
                                            _currentPageIndex = 0;
                                          });
                                        }
                                      }
                                    });
                                  } else if (_currentPageIndex > 0) {
                                    final oldTopIndex =
                                        filteredTransactions.indexWhere(
                                      (tx) => tx.id == _topPostId,
                                    );
                                    final count =
                                        oldTopIndex > 0 ? oldTopIndex : 1;
                                    if (count != _newPostsCount) {
                                      WidgetsBinding.instance
                                          .addPostFrameCallback((_) {
                                        if (mounted) {
                                          setState(() {
                                            _newPostsCount = count;
                                          });
                                        }
                                      });
                                    }
                                  } else {
                                    _topPostId = currentTopId;
                                    if (_newPostsCount != 0) {
                                      WidgetsBinding.instance
                                          .addPostFrameCallback((_) {
                                        if (mounted) {
                                          setState(() {
                                            _newPostsCount = 0;
                                          });
                                        }
                                      });
                                    }
                                  }
                                }
                              }

                              if (widget.isActive &&
                                  currentTransaction != null &&
                                  _subscribedPostId !=
                                      (isCurrentPostPending
                                          ? null
                                          : currentTransaction.id)) {
                                WidgetsBinding.instance
                                    .addPostFrameCallback((_) {
                                  if (mounted && widget.isActive) {
                                    _recordViewIfNeeded(currentTransaction);
                                    _updateActivePostReactionSubscription(
                                        isCurrentPostPending
                                            ? null
                                            : currentTransaction,
                                        myUid);
                                  }
                                });
                              }

                              final barBottomOffset =
                                  (_screenSize.height < 740) ? 104.0 : 106.0;
                              final keyboardHeight =
                                  MediaQuery.of(context).viewInsets.bottom;
                              final currentBarBottom =
                                  (_isReplyingOnFeed || keyboardHeight > 0)
                                      ? (keyboardHeight > 0
                                          ? keyboardHeight + 12.0
                                          : barBottomOffset)
                                      : barBottomOffset;

                              return PopScope(
                                canPop: !_isReplyingOnFeed,
                                onPopInvokedWithResult: (didPop, _) {
                                  if (!didPop && _isReplyingOnFeed) {
                                    FocusScope.of(context).unfocus();
                                    setState(() {
                                      _isReplyingOnFeed = false;
                                    });
                                  }
                                },
                                child: Stack(
                                  children: [
                                    Positioned.fill(
                                      child: PageView.builder(
                                        key: ValueKey(
                                            'feed_pageview_$selectedUserId'),
                                        controller: _pageController,
                                        physics: _isReplyingOnFeed
                                            ? const NeverScrollableScrollPhysics()
                                            : const PageScrollPhysics(),
                                        scrollDirection: Axis.vertical,
                                        allowImplicitScrolling: true,
                                        itemCount: filteredTransactions.length,
                                        onPageChanged: (index) {
                                          setState(() {
                                            _currentPageIndex = index;
                                            if (index == 0) {
                                              _newPostsCount = 0;
                                              _topPostId = filteredTransactions
                                                      .isNotEmpty
                                                  ? filteredTransactions
                                                      .first.id
                                                  : null;
                                            }
                                          });
                                          _preloadUpcomingVideos(
                                              filteredTransactions, index);
                                          if (widget.isActive &&
                                              index >= 0 &&
                                              index <
                                                  filteredTransactions.length) {
                                            final activeTx =
                                                filteredTransactions[index];
                                            _recordViewIfNeeded(activeTx);
                                            _updateActivePostReactionSubscription(
                                                activeTx.id == draft?.id
                                                    ? null
                                                    : activeTx,
                                                myUid);
                                          }
                                        },
                                        itemBuilder: (context, index) {
                                          final tx =
                                              filteredTransactions[index];

                                          return _FeedPostPage(
                                            transaction: tx,
                                            isPending: tx.id == draft?.id,
                                            palette: palette,
                                            isActive: widget.isActive &&
                                                (index == _currentPageIndex),
                                            isReplying: _isReplyingOnFeed &&
                                                (index == _currentPageIndex),
                                          );
                                        },
                                      ),
                                    ),

                                    // Floating Dropdown Banner for New Posts (Slide-down under dropdown header)
                                    Positioned(
                                      top: 72.0,
                                      left: 0,
                                      right: 0,
                                      child: SafeArea(
                                        bottom: false,
                                        child: NewPostFloatingBanner(
                                          newPostsCount: _newPostsCount,
                                          onTap: () {
                                            _pageController.animateToPage(
                                              0,
                                              duration: const Duration(
                                                  milliseconds: 400),
                                              curve: Curves.easeOutCubic,
                                            );
                                            setState(() {
                                              _currentPageIndex = 0;
                                              _newPostsCount = 0;
                                              _topPostId = filteredTransactions
                                                      .isNotEmpty
                                                  ? filteredTransactions
                                                      .first.id
                                                  : null;
                                            });
                                          },
                                        ),
                                      ),
                                    ),

                                    // Tap Outside Barrier to dismiss reply mode with Dimming overlay
                                    if (_isReplyingOnFeed)
                                      Positioned.fill(
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            FocusScope.of(context).unfocus();
                                            setState(() {
                                              _isReplyingOnFeed = false;
                                            });
                                          },
                                          child: TweenAnimationBuilder<double>(
                                            tween: Tween(begin: 0.0, end: 1.0),
                                            duration: const Duration(
                                                milliseconds: 220),
                                            curve: Curves.easeOutCubic,
                                            builder: (context, val, child) {
                                              return Container(
                                                color: Colors.black.withValues(
                                                    alpha: 0.65 * val),
                                              );
                                            },
                                          ),
                                        ),
                                      ),

                                    // Fixed Global Floating Bar (Own Post: PostActivityBar | Friend Post: FeedReactionInputBar)
                                    if (currentTransaction != null)
                                      AnimatedPositioned(
                                        duration: Duration(
                                            milliseconds: (_isReplyingOnFeed &&
                                                    keyboardHeight > 0)
                                                ? 0
                                                : 220),
                                        curve: Curves.easeOutCubic,
                                        bottom: currentBarBottom,
                                        left: AppSizes.pagePadding,
                                        right: AppSizes.pagePadding,
                                        child: SafeArea(
                                          top: false,
                                          child: Center(
                                            child: _FeedActions(
                                              palette: palette,
                                              showCamera: isCurrentPostOwner ||
                                                  !_isReplyingOnFeed,
                                              onShare: isCurrentPostOwner &&
                                                      !isCurrentPostPending
                                                  ? () => _sharePost(context,
                                                      currentTransaction)
                                                  : null,
                                              child: isCurrentPostOwner
                                                  ? (!isCurrentPostPending &&
                                                          currentTransaction
                                                                  .privacy !=
                                                              'private'
                                                      ? PostActivityBar(
                                                          key: ValueKey(
                                                              'activity_bar_${currentTransaction.id}'),
                                                          transaction:
                                                              currentTransaction,
                                                          isDark:
                                                              AppColors.isDark(
                                                                  context),
                                                        )
                                                      : const SizedBox.shrink())
                                                  : Builder(
                                                      builder: (context) {
                                                        UserModel? targetUser =
                                                            friendProfiles
                                                                .where((u) =>
                                                                    u.uid ==
                                                                    currentTransaction
                                                                        .userId)
                                                                .firstOrNull;

                                                        final authorName = (targetUser
                                                                    ?.name
                                                                    .trim()
                                                                    .isNotEmpty ==
                                                                true)
                                                            ? targetUser!.name
                                                                .trim()
                                                            : (targetUser
                                                                        ?.username
                                                                        .trim()
                                                                        .isNotEmpty ==
                                                                    true
                                                                ? targetUser!
                                                                    .username
                                                                    .trim()
                                                                : 'Bạn bè');
                                                        final authorAvatar =
                                                            targetUser
                                                                    ?.avatarUrl ??
                                                                '';
                                                        final authorFrame =
                                                            targetUser
                                                                    ?.avatarFrame ??
                                                                'default';

                                                        return FeedReactionInputBar(
                                                          key: ValueKey(
                                                              'feed_bar_${currentTransaction.id}'),
                                                          isReplying:
                                                              _isReplyingOnFeed,
                                                          isDark:
                                                              AppColors.isDark(
                                                                  context),
                                                          authorName:
                                                              authorName,
                                                          authorId:
                                                              currentTransaction
                                                                  .userId,
                                                          authorAvatar:
                                                              authorAvatar,
                                                          authorFrame:
                                                              authorFrame,
                                                          onReplyingChanged:
                                                              (replying) {
                                                            if (_isReplyingOnFeed !=
                                                                replying) {
                                                              setState(() {
                                                                _isReplyingOnFeed =
                                                                    replying;
                                                              });
                                                            }
                                                          },
                                                          onSendReply:
                                                              (text) async {
                                                            final authUser = context
                                                                .read<
                                                                    AuthController>()
                                                                .user;
                                                            final chatCtrl =
                                                                context.read<
                                                                    ChatController>();
                                                            final userRepo =
                                                                context.read<
                                                                    UserRepository>();
                                                            final myUid =
                                                                authUser?.uid ??
                                                                    '';
                                                            final profile = context
                                                                .read<
                                                                    ProfileController>()
                                                                .user;
                                                            final myName = (profile
                                                                        ?.name
                                                                        .trim()
                                                                        .isNotEmpty ==
                                                                    true)
                                                                ? profile!.name
                                                                    .trim()
                                                                : (profile?.username
                                                                            .trim()
                                                                            .isNotEmpty ==
                                                                        true
                                                                    ? profile!
                                                                        .username
                                                                        .trim()
                                                                    : (authUser?.displayName?.trim().isNotEmpty ==
                                                                            true
                                                                        ? authUser!
                                                                            .displayName!
                                                                            .trim()
                                                                        : 'Bạn'));
                                                            final myAvatar =
                                                                profile?.avatarUrl ??
                                                                    '';

                                                            final isGroupPost = (currentTransaction
                                                                        .privacy ==
                                                                    'group') ||
                                                                (currentTransaction
                                                                            .groupId !=
                                                                        null &&
                                                                    currentTransaction
                                                                        .groupId!
                                                                        .trim()
                                                                        .isNotEmpty);
                                                            final bottomInset =
                                                                MediaQuery.of(
                                                                        context)
                                                                    .viewInsets
                                                                    .bottom;

                                                            // Robustly resolve author information (even if author is not a direct friend)
                                                            String
                                                                finalAuthorName =
                                                                authorName;
                                                            String
                                                                finalAuthorAvatar =
                                                                authorAvatar;
                                                            String
                                                                finalAuthorFrame =
                                                                authorFrame;

                                                            if ((finalAuthorName
                                                                        .isEmpty ||
                                                                    finalAuthorName ==
                                                                        'Bạn bè' ||
                                                                    finalAuthorName ==
                                                                        'Thành viên') &&
                                                                currentTransaction
                                                                    .userId
                                                                    .isNotEmpty &&
                                                                currentTransaction
                                                                        .userId !=
                                                                    myUid) {
                                                              try {
                                                                final fetchedUser =
                                                                    await userRepo
                                                                        .getUserProfile(
                                                                            currentTransaction.userId);
                                                                if (fetchedUser !=
                                                                    null) {
                                                                  finalAuthorName = fetchedUser
                                                                          .name
                                                                          .trim()
                                                                          .isNotEmpty
                                                                      ? fetchedUser
                                                                          .name
                                                                          .trim()
                                                                      : (fetchedUser
                                                                              .username
                                                                              .trim()
                                                                              .isNotEmpty
                                                                          ? fetchedUser
                                                                              .username
                                                                              .trim()
                                                                          : 'Thành viên');
                                                                  finalAuthorAvatar =
                                                                      fetchedUser
                                                                          .avatarUrl;
                                                                  finalAuthorFrame =
                                                                      fetchedUser
                                                                          .avatarFrame;
                                                                }
                                                              } catch (_) {}
                                                            }

                                                            bool success =
                                                                false;
                                                            if (isGroupPost &&
                                                                currentTransaction
                                                                        .groupId !=
                                                                    null &&
                                                                currentTransaction
                                                                    .groupId!
                                                                    .trim()
                                                                    .isNotEmpty) {
                                                              final gId =
                                                                  currentTransaction
                                                                      .groupId!
                                                                      .trim();
                                                              success =
                                                                  await chatCtrl
                                                                      .sendGroupPostReply(
                                                                groupId: gId,
                                                                senderId: myUid,
                                                                senderName:
                                                                    myName,
                                                                senderAvatar:
                                                                    myAvatar,
                                                                text: text,
                                                                postId:
                                                                    currentTransaction
                                                                        .id,
                                                                postImageUrl:
                                                                    currentTransaction
                                                                        .displayImageUrl,
                                                                postCaption:
                                                                    currentTransaction
                                                                        .caption,
                                                                postCreatedAt:
                                                                    currentTransaction
                                                                        .createdAt,
                                                                postAuthorName:
                                                                    finalAuthorName,
                                                                postAuthorAvatar:
                                                                    finalAuthorAvatar,
                                                                postAuthorFrame:
                                                                    finalAuthorFrame,
                                                                postOwnerId:
                                                                    currentTransaction
                                                                        .userId,
                                                              );
                                                            } else {
                                                              success =
                                                                  await chatCtrl
                                                                      .sendPostReply(
                                                                myUid: myUid,
                                                                friendUid:
                                                                    currentTransaction
                                                                        .userId,
                                                                text: text,
                                                                postId:
                                                                    currentTransaction
                                                                        .id,
                                                                postImageUrl:
                                                                    currentTransaction
                                                                        .displayImageUrl,
                                                                postCaption:
                                                                    currentTransaction
                                                                        .caption,
                                                                postCreatedAt:
                                                                    currentTransaction
                                                                        .createdAt,
                                                                postAuthorName:
                                                                    finalAuthorName,
                                                                postAuthorAvatar:
                                                                    finalAuthorAvatar,
                                                                postAuthorFrame:
                                                                    finalAuthorFrame,
                                                                postOwnerId:
                                                                    currentTransaction
                                                                        .userId,
                                                              );
                                                            }

                                                            if (success &&
                                                                mounted) {
                                                              final screenSize =
                                                                  _screenSize;
                                                              final originY =
                                                                  screenSize
                                                                          .height -
                                                                      (bottomInset +
                                                                          65.0);
                                                              _flyingOverlayKey
                                                                  .currentState
                                                                  ?.triggerReaction(
                                                                '💬',
                                                                originOffset:
                                                                    Offset(
                                                                  screenSize
                                                                          .width /
                                                                      2,
                                                                  originY,
                                                                ),
                                                                particleCount:
                                                                    14,
                                                              );
                                                            }

                                                            return success;
                                                          },
                                                          onOpenChat: () async {
                                                            if (_isFilterMenuOpen) {
                                                              setState(() {
                                                                _isFilterMenuOpen =
                                                                    false;
                                                              });
                                                            }

                                                            final isGroupPost = (currentTransaction
                                                                        .privacy ==
                                                                    'group') ||
                                                                (currentTransaction
                                                                            .groupId !=
                                                                        null &&
                                                                    currentTransaction
                                                                        .groupId!
                                                                        .trim()
                                                                        .isNotEmpty);

                                                            UserModel?
                                                                targetUser =
                                                                friendProfiles
                                                                    .where((u) =>
                                                                        u.uid ==
                                                                        currentTransaction
                                                                            .userId)
                                                                    .firstOrNull;
                                                            targetUser ??= await context
                                                                .read<
                                                                    UserRepository>()
                                                                .getUserProfile(
                                                                    currentTransaction
                                                                        .userId);

                                                            if (isGroupPost &&
                                                                currentTransaction
                                                                        .groupId !=
                                                                    null &&
                                                                currentTransaction
                                                                    .groupId!
                                                                    .trim()
                                                                    .isNotEmpty) {
                                                              final gId =
                                                                  currentTransaction
                                                                      .groupId!
                                                                      .trim();
                                                              final gName = currentTransaction
                                                                          .groupName
                                                                          ?.trim()
                                                                          .isNotEmpty ==
                                                                      true
                                                                  ? currentTransaction
                                                                      .groupName!
                                                                      .trim()
                                                                  : 'Nhóm';
                                                              if (context
                                                                  .mounted) {
                                                                Navigator
                                                                    .pushNamed(
                                                                  context,
                                                                  RouteNames
                                                                      .groupChatConversation,
                                                                  arguments: {
                                                                    'groupId':
                                                                        gId,
                                                                    'groupName':
                                                                        gName,
                                                                    'memberUids':
                                                                        currentTransaction
                                                                            .groupMemberIds,
                                                                    'initialPostReply':
                                                                        currentTransaction,
                                                                    'initialPostAuthor':
                                                                        targetUser,
                                                                  },
                                                                );
                                                              }
                                                              return;
                                                            }

                                                            if (targetUser !=
                                                                    null &&
                                                                context
                                                                    .mounted) {
                                                              Navigator
                                                                  .pushNamed(
                                                                context,
                                                                RouteNames
                                                                    .chatConversation,
                                                                arguments: {
                                                                  'friend':
                                                                      targetUser,
                                                                  'initialPostReply':
                                                                      currentTransaction,
                                                                },
                                                              );
                                                            }
                                                          },
                                                          onSelectEmoji:
                                                              (emoji) {
                                                            final authUser = context
                                                                .read<
                                                                    AuthController>()
                                                                .user;
                                                            final myUid =
                                                                authUser?.uid ??
                                                                    '';
                                                            final profile = context
                                                                .read<
                                                                    ProfileController>()
                                                                .user;
                                                            final myName = (profile
                                                                        ?.name
                                                                        .trim()
                                                                        .isNotEmpty ==
                                                                    true)
                                                                ? profile!.name
                                                                    .trim()
                                                                : (profile?.username
                                                                            .trim()
                                                                            .isNotEmpty ==
                                                                        true
                                                                    ? profile!
                                                                        .username
                                                                        .trim()
                                                                    : (authUser?.displayName?.trim().isNotEmpty ==
                                                                            true
                                                                        ? authUser!
                                                                            .displayName!
                                                                            .trim()
                                                                        : 'Bạn'));
                                                            final myAvatar =
                                                                profile?.avatarUrl ??
                                                                    '';

                                                            final screenSize =
                                                                _screenSize;
                                                            final originY =
                                                                screenSize
                                                                        .height -
                                                                    barBottomOffset -
                                                                    27.0;

                                                            HapticFeedback
                                                                .mediumImpact();
                                                            _flyingOverlayKey
                                                                .currentState
                                                                ?.triggerReaction(
                                                              emoji,
                                                              originOffset:
                                                                  Offset(
                                                                screenSize
                                                                        .width /
                                                                    2,
                                                                originY,
                                                              ),
                                                            );

                                                            context
                                                                .read<
                                                                    ChatController>()
                                                                .sendPostReaction(
                                                                  postId:
                                                                      currentTransaction
                                                                          .id,
                                                                  postOwnerId:
                                                                      currentTransaction
                                                                          .userId,
                                                                  myUid: myUid,
                                                                  userName:
                                                                      myName,
                                                                  userAvatar:
                                                                      myAvatar,
                                                                  emoji: emoji,
                                                                  postImageUrl:
                                                                      currentTransaction
                                                                          .displayImageUrl,
                                                                  postCaption:
                                                                      currentTransaction
                                                                          .caption,
                                                                  postCreatedAt:
                                                                      currentTransaction
                                                                          .createdAt,
                                                                );
                                                          },
                                                        );
                                                      },
                                                    ),
                                            ),
                                          ),
                                        ),
                                      ),

                                    // Blurred Backdrop Barrier when dropdown is open (covers posts, activity bar & message input bar)
                                    if (_isFilterMenuOpen)
                                      Positioned.fill(
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            setState(() {
                                              _isFilterMenuOpen = false;
                                            });
                                          },
                                          child: TweenAnimationBuilder<double>(
                                            tween: Tween(begin: 0.0, end: 1.0),
                                            duration: const Duration(
                                                milliseconds: 180),
                                            curve: Curves.easeOut,
                                            builder: (context, val, child) {
                                              return ClipRect(
                                                child: BackdropFilter(
                                                  filter: ImageFilter.blur(
                                                    sigmaX: 10 * val,
                                                    sigmaY: 10 * val,
                                                  ),
                                                  child: Container(
                                                    color:
                                                        Colors.black.withValues(
                                                      alpha: 0.35 * val,
                                                    ),
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                      ),

                                    Positioned(
                                      top: 8,
                                      left: 14,
                                      right: 14,
                                      child: SafeArea(
                                        bottom: false,
                                        child: _FeedHeader(
                                          myProfile: myProfile,
                                          friendProfiles: friendProfiles,
                                          closeFriendIds: closeFriendIds,
                                          userGroups: userGroups,
                                          selectedUserId: selectedUserId,
                                          feedTransactions: galleryTransactions,
                                          isMenuOpen: _isFilterMenuOpen,
                                          onMenuOpenChanged: (open) {
                                            setState(() {
                                              _isFilterMenuOpen = open;
                                            });
                                          },
                                          onOpenGallery: () {
                                            _openGallery(
                                              context: context,
                                              transactions: galleryTransactions,
                                              palette: palette,
                                            );
                                          },
                                          onMessagesTap: () {
                                            if (_isFilterMenuOpen) {
                                              setState(() {
                                                _isFilterMenuOpen = false;
                                              });
                                            }
                                            Navigator.pushNamed(
                                              context,
                                              RouteNames.chatList,
                                            );
                                          },
                                          onSelected: _changeFilter,
                                          palette: palette,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Future<List<UserModel>> _loadFriendProfiles(
    BuildContext context,
    List<String> friendIds,
  ) async {
    final repo = context.read<UserRepository>();
    final futures = friendIds.map((id) => repo.getUserProfile(id)).toList();
    final results = await Future.wait(futures);

    return results.whereType<UserModel>().toList();
  }

  List<TransactionModel> _filterTransactions({
    required List<TransactionModel> allTransactions,
    required String myUid,
    required String selectedUserId,
    List<String> closeFriendIds = const [],
  }) {
    final Map<String, TransactionModel> dedup = {};
    for (final tx in allTransactions) {
      dedup[tx.id] = tx;
    }
    final list = dedup.values.toList();

    if (selectedUserId == 'all') {
      return list;
    }

    if (selectedUserId == 'me') {
      return list.where((e) => e.userId == myUid).toList();
    }

    if (selectedUserId == 'close_friends') {
      return list.where((e) => closeFriendIds.contains(e.userId)).toList();
    }

    if (selectedUserId.startsWith('group:')) {
      final targetGroupId = selectedUserId.substring(6);
      return list.where((e) => e.groupId == targetGroupId).toList();
    }

    return list.where((e) => e.userId == selectedUserId).toList();
  }
}

class _FilteredEmptyFeed extends StatefulWidget {
  final String selectedUserId;
  final List<UserModel> friendProfiles;
  final List<String> closeFriendIds;
  final List<Map<String, dynamic>> userGroups;
  final UserModel? myProfile;
  final String selectedUserIdValue;
  final List<TransactionModel> feedTransactions;
  final _FeedPalette palette;
  final ValueChanged<String> onSelected;

  const _FilteredEmptyFeed({
    required this.selectedUserId,
    required this.friendProfiles,
    required this.closeFriendIds,
    this.userGroups = const [],
    required this.myProfile,
    required this.selectedUserIdValue,
    required this.feedTransactions,
    required this.palette,
    required this.onSelected,
  });

  @override
  State<_FilteredEmptyFeed> createState() => _FilteredEmptyFeedState();
}

class _FilteredEmptyFeedState extends State<_FilteredEmptyFeed> {
  bool _isMenuOpen = false;

  String _emptyFilterText(BuildContext context) {
    if (widget.selectedUserId == 'me') {
      return context.l10n.youHaveNoPosts;
    }

    if (widget.selectedUserId == 'all') {
      return context.l10n.noPostsYet;
    }

    if (widget.selectedUserId == 'close_friends') {
      final isEn = context.watch<ProfileController>().languageCode == 'en';
      return isEn
          ? 'No posts from close friends yet'
          : 'Chưa có bài viết nào từ bạn thân';
    }

    UserModel? selectedFriend;

    for (final friend in widget.friendProfiles) {
      if (friend.uid == widget.selectedUserId) {
        selectedFriend = friend;
        break;
      }
    }

    final name = selectedFriend?.name.trim().isNotEmpty == true
        ? selectedFriend!.name.trim()
        : selectedFriend?.username.trim().isNotEmpty == true
            ? selectedFriend!.username.trim()
            : context.l10n.someone;

    return context.l10n.userHasNoPosts(name);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.dynamic_feed_outlined,
                    size: 56,
                    color: widget.palette.accent.withValues(alpha: 0.8),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    _emptyFilterText(context),
                    textAlign: TextAlign.center,
                    style: AppTextStyles.sectionTitle(context).copyWith(
                      color: widget.palette.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        Positioned(
          left: AppSizes.pagePadding,
          right: AppSizes.pagePadding,
          bottom: MediaQuery.sizeOf(context).height < 740 ? 104 : 106,
          child: SafeArea(
            top: false,
            child: Center(child: _FeedActions(palette: widget.palette)),
          ),
        ),

        // Blurred Backdrop Barrier when dropdown is open in empty state
        if (_isMenuOpen)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                setState(() {
                  _isMenuOpen = false;
                });
              },
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                builder: (context, val, child) {
                  return ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(
                        sigmaX: 10 * val,
                        sigmaY: 10 * val,
                      ),
                      child: Container(
                        color: Colors.black.withValues(
                          alpha: 0.35 * val,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

        Positioned(
          top: 8,
          left: 14,
          right: 14,
          child: SafeArea(
            bottom: false,
            child: _FeedHeader(
              myProfile: widget.myProfile,
              friendProfiles: widget.friendProfiles,
              closeFriendIds: widget.closeFriendIds,
              selectedUserId: widget.selectedUserIdValue,
              feedTransactions: widget.feedTransactions,
              isMenuOpen: _isMenuOpen,
              onMenuOpenChanged: (open) {
                setState(() {
                  _isMenuOpen = open;
                });
              },
              onOpenGallery: () {},
              onMessagesTap: () {
                Navigator.pushNamed(
                  context,
                  RouteNames.chatList,
                );
              },
              onSelected: widget.onSelected,
              palette: widget.palette,
            ),
          ),
        ),
      ],
    );
  }
}

class _FeedEmptyState extends StatelessWidget {
  final _FeedPalette palette;

  const _FeedEmptyState({
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.accent.withValues(alpha: 0.16),
              ),
              child: Icon(
                Icons.dynamic_feed_outlined,
                size: 54,
                color: palette.accent,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              context.l10n.emptyFeedFriends,
              textAlign: TextAlign.center,
              style: AppTextStyles.pageTitle(context).copyWith(
                color: palette.textPrimary,
                fontSize: 24,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              context.l10n.emptyFeedFriendsSubtitle,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySecondary(context).copyWith(
                color: palette.textSecondary,
                fontSize: 15,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedPostPage extends StatelessWidget {
  final TransactionModel transaction;
  final _FeedPalette palette;
  final bool isActive;
  final bool isReplying;
  final bool isPending;

  const _FeedPostPage({
    required this.transaction,
    required this.palette,
    this.isActive = true,
    this.isReplying = false,
    this.isPending = false,
  });

  String _localizedCategoryLabel(BuildContext context, String category) {
    final l10n = context.l10n;
    switch (category.trim()) {
      case 'Ăn uống':
      case 'Food':
        return l10n.food;
      case 'Mua sắm':
      case 'Shopping':
        return l10n.shopping;
      case 'Đi lại':
      case 'Transport':
        return l10n.transport;
      case 'Giải trí':
      case 'Entertainment':
        return l10n.entertainment;
      case 'Học tập':
      case 'Education':
        return l10n.education;
      case 'Lương':
      case 'Salary':
        return l10n.salary;
      case 'Quà tặng':
      case 'Gift':
        return l10n.gift;
      case 'Khác':
      case 'Other':
        return l10n.other;
      default:
        return BudgetNameLocalizer.display(context, category);
    }
  }

  String _formatFeedTime(BuildContext context, DateTime createdAt) {
    final now = DateTime.now();

    final safeCreatedAt = createdAt.isAfter(now) ? now : createdAt;
    final diff = now.difference(safeCreatedAt);

    if (diff.inSeconds < 60) {
      return context.l10n.justNow;
    }

    if (diff.inMinutes < 60) {
      return context.l10n.minutesAgo(diff.inMinutes);
    }

    if (diff.inHours < 24) {
      return context.l10n.hoursAgo(diff.inHours);
    }

    if (diff.inDays <= 7) {
      return context.l10n.daysAgo(diff.inDays);
    }

    final locale = Localizations.localeOf(context).languageCode;
    final isVietnamese = locale == 'vi';

    if (now.year == createdAt.year) {
      if (isVietnamese) {
        return '${createdAt.day} thg ${createdAt.month}';
      }
      return DateFormat('d MMM', 'en').format(createdAt);
    }

    if (isVietnamese) {
      return '${createdAt.day} thg ${createdAt.month}, ${createdAt.year}';
    }
    return DateFormat('d MMM, y', 'en').format(createdAt);
  }

  Future<void> _deleteFailedPostHelper(
      BuildContext context, TransactionModel transaction) async {
    final l10n = context.l10n;
    final isEn = context.read<ProfileController>().languageCode == 'en';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.momentViewerDeleteConfirmTitle),
          content: Text(isEn
              ? 'Are you sure you want to delete this failed post and remove cached media?'
              : 'Bạn có chắc muốn xoá bài viết này và xoá bộ nhớ tạm của ảnh?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                l10n.delete,
                style: const TextStyle(color: AppColors.expense),
              ),
            ),
          ],
        );
      },
    );

    if (confirm != true || !context.mounted) return;

    await FailedPostService.instance.deleteFailedPost(transaction.id);
    if (!context.mounted) return;
    context.read<FeedController>().removeDeletedTransaction(transaction.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: AppDurations.snackBar,
        content: Text(isEn ? 'Deleted post' : 'Đã xoá bài viết'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewerUid = context.read<AuthController>().user?.uid;
    final isOwner = viewerUid == transaction.userId;
    final currency = context.watch<ProfileController>().currency;
    final localizedCategory =
        _localizedCategoryLabel(context, transaction.category);

    final amountText = AppCurrencyFormatter.formatFromVnd(
      amountVnd: transaction.amount,
      currency: currency,
    );

    return FutureBuilder<UserModel?>(
      future: context.read<UserRepository>().getUserProfile(transaction.userId),
      builder: (context, snapshot) {
        final user = snapshot.data;

        return LayoutBuilder(
          builder: (context, constraints) {
            final screenSize = MediaQuery.sizeOf(context);
            final maxWidth = constraints.maxWidth > 0
                ? constraints.maxWidth
                : screenSize.width;
            final maxHeight = (screenSize.height > 0)
                ? screenSize.height
                : constraints.maxHeight;

            final isShort = maxHeight < 740;
            final isVoiceExpense = transaction.isVoiceExpense;
            final hasNote = transaction.note.trim().isNotEmpty &&
                !isVoiceExpense &&
                isOwner;
            final hasAmount = isOwner || transaction.privacy == 'group';

            final topSpacing = isShort
                ? ((maxHeight < 660) ? 84.0 : 96.0)
                : ((maxHeight < 800) ? 120.0 : 140.0);
            final itemGap = isShort ? 8.0 : 12.0;
            final bottomPadding = isShort ? 72.0 : 80.0;

            final infoOverhead = 32.0 +
                (hasNote ? (itemGap * 0.6 + 22.0) : 0.0) +
                (hasAmount ? (itemGap * 0.6 + 22.0) : 0.0) +
                itemGap;

            final totalOverhead = topSpacing + bottomPadding + infoOverhead;
            final maxAvailableImageHeight = maxHeight - totalOverhead;
            final imageSize = math
                .min(maxWidth, maxAvailableImageHeight)
                .clamp(160.0, maxWidth);

            return Container(
              width: double.infinity,
              height: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.isDark(context) ? palette.background : null,
                gradient: AppColors.isDark(context)
                    ? null
                    : LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          palette.topGradient,
                          palette.bottomGradient,
                        ],
                      ),
              ),
              child: Padding(
                padding: EdgeInsets.only(bottom: bottomPadding),
                child: Column(
                  children: [
                    SizedBox(height: topSpacing),
                    SizedBox(
                      width: imageSize,
                      height: imageSize,
                      child: _MainSquarePost(
                        transaction: transaction,
                        palette: palette,
                        isOwner: isOwner,
                        isActive: isActive && !isPending,
                      ),
                    ),
                    SizedBox(height: itemGap),
                    if (isPending)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: palette.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(context.l10n.sending,
                              style: TextStyle(color: palette.textPrimary)),
                        ],
                      )
                    else if (transaction.isFailed)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: _FailedPostActionBar(
                          key: ValueKey('failed_bar_${transaction.id}'),
                          transaction: transaction,
                          onRetry: () => FailedPostService.instance
                              .retryPost(context, transaction.id),
                          onDelete: () =>
                              _deleteFailedPostHelper(context, transaction),
                        ),
                      )
                    else
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        opacity: isReplying ? 0.0 : 1.0,
                        child: IgnorePointer(
                          ignoring: isReplying,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _UploaderInfo(
                                user: user,
                                timeText: _formatFeedTime(
                                    context, transaction.createdAt),
                                palette: palette,
                                isPrivate: transaction.privacy == 'private',
                                isOwner: isOwner,
                              ),
                              if (hasAmount) ...[
                                SizedBox(height: itemGap * 0.6),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24),
                                  child: Builder(
                                    builder: (context) {
                                      final isGroupDeposit =
                                          transaction.isGroupContribution ||
                                              (transaction.privacy == 'group' &&
                                                  (transaction.category ==
                                                          'Quỹ nhóm' ||
                                                      transaction.category ==
                                                          'Group Fund'));

                                      final isExpense =
                                          transaction.type == 'expense' &&
                                              !isGroupDeposit;
                                      final prefix = isExpense ? '-' : '+';
                                      final amountColor = isExpense
                                          ? AppColors.expense
                                          : AppColors.income;

                                      return Text(
                                        '$prefix$amountText • $localizedCategory',
                                        textAlign: TextAlign.center,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: amountColor,
                                          fontWeight: FontWeight.w800,
                                          fontSize: isShort ? 14 : 15,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                              if (hasNote) ...[
                                SizedBox(height: itemGap * 0.6),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24),
                                  child: Text(
                                    transaction.note.trim(),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.bodySecondary(context)
                                        .copyWith(
                                      color: palette.textSecondary,
                                      fontSize: isShort ? 13 : 14,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    const Spacer(),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _FeedHeader extends StatefulWidget {
  final UserModel? myProfile;
  final List<UserModel> friendProfiles;
  final List<String> closeFriendIds;
  final List<Map<String, dynamic>> userGroups;
  final String selectedUserId;
  final List<TransactionModel> feedTransactions;
  final bool isMenuOpen;
  final ValueChanged<bool> onMenuOpenChanged;
  final VoidCallback onOpenGallery;
  final VoidCallback onMessagesTap;
  final ValueChanged<String> onSelected;
  final _FeedPalette palette;

  const _FeedHeader({
    required this.myProfile,
    required this.friendProfiles,
    this.closeFriendIds = const [],
    this.userGroups = const [],
    required this.selectedUserId,
    required this.feedTransactions,
    required this.isMenuOpen,
    required this.onMenuOpenChanged,
    required this.onOpenGallery,
    required this.onMessagesTap,
    required this.onSelected,
    required this.palette,
  });

  @override
  State<_FeedHeader> createState() => _FeedHeaderState();
}

class _FeedHeaderState extends State<_FeedHeader> {
  String _shortName(
    BuildContext context,
    String value, {
    int maxLength = 12,
  }) {
    final name = value.trim();

    if (name.isEmpty) return context.l10n.friendsTitle;

    if (name.length <= maxLength) {
      return name;
    }

    return '${name.substring(0, maxLength).trimRight()}...';
  }

  String _displayName(UserModel user) {
    return user.name.isNotEmpty ? user.name : user.username;
  }

  Color _parseGroupColor(Map<String, dynamic> group) {
    final rawColor = group['color'] ?? group['colorHex'] ?? group['groupColor'];
    if (rawColor == null) return const Color(0xFF79AFFF);

    if (rawColor is int) {
      return Color(rawColor);
    }

    final colorStr = rawColor.toString().trim();
    if (colorStr.isEmpty) return const Color(0xFF79AFFF);

    try {
      final hex = colorStr.replaceAll('#', '').replaceAll('0x', '');
      if (hex.length == 6) {
        return Color(int.parse('FF$hex', radix: 16));
      } else if (hex.length == 8) {
        return Color(int.parse(hex, radix: 16));
      }
    } catch (_) {}

    return const Color(0xFF79AFFF);
  }

  String _selectedLabel(BuildContext context) {
    if (widget.selectedUserId == 'all') return context.l10n.everyone;
    if (widget.selectedUserId == 'me') return context.l10n.you;
    if (widget.selectedUserId == 'close_friends') {
      return context.l10n.closeFriends;
    }

    if (widget.selectedUserId.startsWith('group:')) {
      final targetGroupId = widget.selectedUserId.substring(6);
      final group = widget.userGroups.firstWhere(
        (g) => (g['id'] ?? '').toString() == targetGroupId,
        orElse: () => {},
      );
      final name = (group['name'] ?? 'Nhóm').toString();
      return _shortName(
        context,
        name,
        maxLength: 10,
      );
    }

    UserModel? selectedFriend;

    for (final friend in widget.friendProfiles) {
      if (friend.uid == widget.selectedUserId) {
        selectedFriend = friend;
        break;
      }
    }

    if (selectedFriend == null) return context.l10n.everyone;

    return _shortName(
      context,
      _displayName(selectedFriend),
      maxLength: 10,
    );
  }

  List<Widget> _buildSelectedLeading() {
    if (widget.selectedUserId == 'all') {
      return [
        Icon(
          Icons.groups_2_outlined,
          color: widget.palette.textPrimary,
          size: 18,
        ),
      ];
    }

    if (widget.selectedUserId == 'me') {
      return [
        Icon(
          Icons.person_outline_rounded,
          color: widget.palette.textPrimary,
          size: 18,
        ),
      ];
    }

    if (widget.selectedUserId == 'close_friends') {
      return [
        const Icon(
          Icons.star_rounded,
          color: Color(0xFFFBBF24),
          size: 20,
        ),
      ];
    }

    if (widget.selectedUserId.startsWith('group:')) {
      final targetGroupId = widget.selectedUserId.substring(6);
      final group = widget.userGroups.firstWhere(
        (g) => (g['id'] ?? '').toString() == targetGroupId,
        orElse: () => {},
      );
      final groupColor = _parseGroupColor(group);

      return [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: groupColor.withValues(alpha: 0.2),
            shape: BoxShape.circle,
            border: Border.all(color: groupColor, width: 1.4),
          ),
          child: Center(
            child: Icon(
              Icons.groups_rounded,
              size: 11,
              color: groupColor,
            ),
          ),
        ),
      ];
    }

    UserModel? selectedFriend;

    for (final friend in widget.friendProfiles) {
      if (friend.uid == widget.selectedUserId) {
        selectedFriend = friend;
        break;
      }
    }

    if (selectedFriend == null) {
      return [
        Icon(
          Icons.groups_2_outlined,
          color: widget.palette.textPrimary,
          size: 18,
        ),
      ];
    }

    return [
      CircleAvatar(
        radius: 10,
        backgroundColor: widget.palette.avatarBackground,
        backgroundImage: selectedFriend.avatarUrl.isNotEmpty
            ? CachedNetworkImageProvider(selectedFriend.avatarUrl)
            : null,
        child: selectedFriend.avatarUrl.isEmpty
            ? AvatarInitials(selectedFriend.name,
                accountId: selectedFriend.uid,
                style: const TextStyle(fontSize: 10))
            : null,
      ),
    ];
  }

  Widget _menuRow({
    required Widget leading,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child: Center(child: leading),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: TextStyle(
                  color: widget.palette.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              color: widget.palette.textSecondary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuDivider() {
    return Divider(
      height: 1,
      thickness: 0.8,
      color: widget.palette.pillBorder,
    );
  }

  void _selectUser(String value) {
    HapticFeedback.selectionClick();
    widget.onMenuOpenChanged(false);
    widget.onSelected(value);
  }

  Widget _buildDropdownMenu(List<UserModel> sortedFriends) {
    final screenSize = MediaQuery.of(context).size;

    return Center(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            width: screenSize.width * 0.68,
            constraints: BoxConstraints(
              maxHeight: screenSize.height * 0.46,
            ),
            decoration: BoxDecoration(
              color: widget.palette.pillBackground,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: widget.palette.pillBorder,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: AppColors.isDark(context) ? 0.24 : 0.10,
                  ),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 1. Mọi người (Everyone)
                  _menuRow(
                    leading: Icon(
                      Icons.groups_2_outlined,
                      size: 17,
                      color: widget.palette.textPrimary,
                    ),
                    label: context.l10n.everyone,
                    onTap: () => _selectUser('all'),
                  ),

                  // 2. Bạn (You)
                  _menuDivider(),
                  _menuRow(
                    leading: Icon(
                      Icons.person_outline_rounded,
                      size: 18,
                      color: widget.palette.textPrimary,
                    ),
                    label: context.l10n.you,
                    onTap: () => _selectUser('me'),
                  ),

                  // 3. Bạn thân (Close Friends) - Only if user has close friends
                  if (widget.closeFriendIds.isNotEmpty) ...[
                    _menuDivider(),
                    _menuRow(
                      leading: const Icon(
                        Icons.star_rounded,
                        size: 20,
                        color: Color(0xFFFBBF24),
                      ),
                      label: context.l10n.closeFriends,
                      onTap: () => _selectUser('close_friends'),
                    ),
                  ],

                  // 4. Nhóm (Groups)
                  if (widget.userGroups.isNotEmpty) ...[
                    _menuDivider(),
                    ...List.generate(widget.userGroups.length, (index) {
                      final group = widget.userGroups[index];
                      final gId = (group['id'] ?? '').toString();
                      final gName = (group['name'] ?? 'Nhóm').toString();
                      final groupColor = _parseGroupColor(group);

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _menuRow(
                            leading: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: groupColor.withValues(alpha: 0.20),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: groupColor,
                                  width: 1.4,
                                ),
                              ),
                              child: Center(
                                child: Icon(
                                  Icons.groups_rounded,
                                  size: 13,
                                  color: groupColor,
                                ),
                              ),
                            ),
                            label: _shortName(
                              context,
                              gName,
                              maxLength: 14,
                            ),
                            onTap: () => _selectUser('group:$gId'),
                          ),
                          if (index != widget.userGroups.length - 1)
                            _menuDivider(),
                        ],
                      );
                    }),
                  ],

                  // 5. Bạn bè (Friends)
                  if (sortedFriends.isNotEmpty) ...[
                    _menuDivider(),
                    ...List.generate(sortedFriends.length, (index) {
                      final friend = sortedFriends[index];
                      final isCloseFriend =
                          widget.closeFriendIds.contains(friend.uid);

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _menuRow(
                            leading: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                CircleAvatar(
                                  radius: 11,
                                  backgroundColor:
                                      widget.palette.avatarBackground,
                                  backgroundImage: friend.avatarUrl.isNotEmpty
                                      ? CachedNetworkImageProvider(
                                          friend.avatarUrl)
                                      : null,
                                  child: friend.avatarUrl.isEmpty
                                      ? AvatarInitials(friend.name,
                                          accountId: friend.uid,
                                          style: const TextStyle(fontSize: 10))
                                      : null,
                                ),
                                if (isCloseFriend)
                                  Positioned(
                                    right: -3,
                                    top: -3,
                                    child: Container(
                                      padding: const EdgeInsets.all(1),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: const Color(0xFFFBBF24),
                                        border: Border.all(
                                          color: widget.palette.pillBackground,
                                          width: 1.2,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.star_rounded,
                                        size: 8,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            label: _shortName(
                              context,
                              _displayName(friend),
                              maxLength: 14,
                            ),
                            onTap: () => _selectUser(friend.uid),
                          ),
                          if (index != sortedFriends.length - 1) _menuDivider(),
                        ],
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sortedFriends = [...widget.friendProfiles]..sort((a, b) {
        final aName = a.name.isNotEmpty ? a.name : a.username;
        final bName = b.name.isNotEmpty ? b.name : b.username;
        return aName.toLowerCase().compareTo(bName.toLowerCase());
      });

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              _HeaderCircleButton(
                icon: Icons.grid_view_rounded,
                palette: widget.palette,
                onTap: widget.feedTransactions.isEmpty
                    ? null
                    : widget.onOpenGallery,
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  widget.onMenuOpenChanged(!widget.isMenuOpen);
                },
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.46,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: widget.palette.pillBackground,
                      borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                      border: Border.all(
                        color: widget.palette.pillBorder,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ..._buildSelectedLeading(),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _selectedLabel(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            softWrap: false,
                            style: TextStyle(
                              color: widget.palette.textPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        AnimatedRotation(
                          turns: widget.isMenuOpen ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOut,
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: widget.palette.textPrimary,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Spacer(),
              _HeaderCircleButton(
                icon: Icons.chat_bubble_outline_rounded,
                tooltip: context.l10n.sendMessageAction,
                palette: widget.palette,
                onTap: widget.onMessagesTap,
              ),
            ],
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, animation) {
            return FadeTransition(
              opacity: animation,
              child: SizeTransition(
                sizeFactor: animation,
                axisAlignment: -1,
                child: child,
              ),
            );
          },
          child: widget.isMenuOpen
              ? Padding(
                  key: const ValueKey('feed-dropdown-open'),
                  padding: const EdgeInsets.only(top: 12),
                  child: _buildDropdownMenu(sortedFriends),
                )
              : const SizedBox(
                  key: ValueKey('feed-dropdown-closed'),
                ),
        ),
      ],
    );
  }
}

class _FeedActions extends StatelessWidget {
  const _FeedActions({
    required this.palette,
    this.child,
    this.onShare,
    this.showCamera = true,
  });

  static const cameraSize = 52.0;
  static const gap = 6.0;
  final VoidCallback? onShare;
  final _FeedPalette palette;
  final Widget? child;
  final bool showCamera;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment:
          onShare != null ? CrossAxisAlignment.center : CrossAxisAlignment.end,
      children: [
        if (showCamera)
          IconButton(
            constraints: const BoxConstraints.tightFor(
                width: cameraSize, height: cameraSize),
            style: IconButton.styleFrom(
              backgroundColor: palette.glassButton,
              foregroundColor: palette.textPrimary,
              side: BorderSide(color: palette.glassBorder),
              shape: const CircleBorder(),
            ),
            icon: Icon(Icons.add_a_photo_rounded,
                size: 24,
                semanticLabel:
                    Localizations.localeOf(context).languageCode == 'vi'
                        ? 'Chụp ảnh'
                        : 'Take photo'),
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.pushNamed(context, RouteNames.addTransaction);
            },
          ),
        if (child != null) ...[
          if (showCamera) const SizedBox(width: gap),
          Expanded(key: const ValueKey('feed-action-content'), child: child!),
        ],
        if (onShare != null) ...[
          const SizedBox(width: gap),
          IconButton(
            constraints: const BoxConstraints.tightFor(
                width: cameraSize, height: cameraSize),
            style: IconButton.styleFrom(
                backgroundColor: palette.glassButton,
                foregroundColor: palette.textPrimary,
                side: BorderSide(color: palette.glassBorder),
                shape: const CircleBorder()),
            icon: Icon(Icons.share_rounded, semanticLabel: context.l10n.share),
            onPressed: onShare,
          ),
        ],
      ],
    );
  }
}

class _HeaderCircleButton extends StatelessWidget {
  final String? tooltip;
  final IconData icon;
  final VoidCallback? onTap;
  final _FeedPalette palette;

  const _HeaderCircleButton({
    this.tooltip,
    required this.icon,
    required this.palette,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;

    final button = InkWell(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              onTap!();
            },
      borderRadius: BorderRadius.circular(28),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 160),
        opacity: disabled ? 0.45 : 1,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.glassButton,
            border: Border.all(
              color: palette.glassBorder,
            ),
          ),
          child: Icon(
            icon,
            color: palette.textPrimary,
            size: 24,
          ),
        ),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

class _MainSquarePost extends StatelessWidget {
  final TransactionModel transaction;
  final _FeedPalette palette;
  final bool isOwner;
  final bool isActive;

  const _MainSquarePost({
    required this.transaction,
    required this.palette,
    this.isOwner = false,
    this.isActive = true,
  });

  @override
  Widget build(BuildContext context) {
    final captionText = transaction.caption.trim();
    final isGroupPost = transaction.privacy == 'group';
    final isCloseFriendsPost = transaction.privacy == 'close_friends';
    final isPrivatePost = transaction.privacy == 'private';
    final groupName = (transaction.groupName?.trim().isNotEmpty == true)
        ? transaction.groupName!.trim()
        : (isGroupPost ? (context.l10n.groupBadge) : null);
    final imageUrl = transaction.displayImageUrl;
    final videoUrl = transaction.playableVideoUrl;
    final hasVideo = transaction.isVideo && videoUrl.isNotEmpty;
    final canZoom = isActive &&
        (hasVideo || (!transaction.isVideo && imageUrl.trim().isNotEmpty));
    final radius = BorderRadius.circular(56);
    final Widget media = hasVideo
        ? _FeedMutedVideoPlayer(
            videoUrl: videoUrl,
            thumbnailUrl: imageUrl,
            category: transaction.category,
            categoryIconCodePoint: transaction.categoryIconCodePoint,
            categoryColorHex: transaction.categoryColorHex,
            isFrontCamera: transaction.isFrontCamera,
            isActive: isActive,
          )
        : TransactionMomentImage(
            imageUrl: imageUrl,
            isVideo: transaction.isVideo,
            category: transaction.category,
            categoryIconCodePoint: transaction.categoryIconCodePoint,
            categoryColorHex: transaction.categoryColorHex,
            fit: BoxFit.cover,
            borderRadius: canZoom ? BorderRadius.zero : radius,
          );

    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (canZoom || hasVideo)
            FeedMediaZoom(
              key: ValueKey(transaction.id),
              enabled: canZoom,
              borderRadius: radius,
              child: media,
            )
          else
            media,

          Positioned.fill(
            child: IgnorePointer(
                child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.16),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.10),
                    Colors.black.withValues(alpha: 0.34),
                  ],
                ),
              ),
            )),
          ),

          // Badge Nhóm / Bạn thân / Riêng tư nằm trên ảnh ở góc trên tay trái
          if (isGroupPost && groupName != null)
            Positioned(
              top: 18,
              left: 20,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.32),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                    width: 0.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.groups_2_rounded,
                      size: 14,
                      color: AppColors.primaryBlue,
                    ),
                    const SizedBox(width: 5),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 150),
                      child: Text(
                        groupName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (isCloseFriendsPost)
            Positioned(
              top: 18,
              left: 20,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.32),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                    width: 0.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(
                    Icons.star_rounded,
                    size: 17,
                    color: Color(0xFFFBBF24),
                  ),
                ),
              ),
            )
          else if (isPrivatePost)
            Positioned(
              top: 18,
              left: 20,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.32),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                    width: 0.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(
                    Icons.lock_rounded,
                    size: 15,
                    color: Colors.white,
                  ),
                ),
              ),
            ),

          // Badge Voice chỉ hiển thị cho chủ nhân bài viết (isOwner == true)
          // Tinh giản chỉ giữ lại icon voice, nền trong suốt nhẹ nhàng
          if (transaction.isVoiceExpense && isOwner)
            Positioned(
              top: 18,
              right: 56,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.32),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.primaryBlue.withValues(alpha: 0.50),
                    width: 0.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(
                    Icons.mic_rounded,
                    size: 16,
                    color: AppColors.primaryBlue,
                  ),
                ),
              ),
            ),

          // Nút tuỳ chọn 3 chấm (Sửa chi tiêu, Chia sẻ, Lưu, Xoá) cho chủ nhân bài viết
          if (isOwner)
            Positioned(
              top: 18,
              right: 18,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.lightImpact();
                  _showPostOptionsMenu(context);
                },
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.32),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                      width: 0.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.more_horiz_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),

          if (captionText.isNotEmpty)
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.34),
                    borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                      width: 1,
                    ),
                  ),
                  child: _buildCaptionWithMentions(
                      context, captionText, transaction),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCaptionWithMentions(
    BuildContext context,
    String text,
    TransactionModel transaction,
  ) {
    final mentionRegex = RegExp(r'(@[a-zA-Z0-9_.]+)');
    final matches = mentionRegex.allMatches(text);

    if (matches.isEmpty) {
      return Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        softWrap: true,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          height: 1.18,
        ),
      );
    }

    final spans = <InlineSpan>[];
    int lastIndex = 0;

    final myUid = context.read<AuthController>().user?.uid;
    final isAuthor = myUid != null && transaction.userId == myUid;

    for (final match in matches) {
      if (match.start > lastIndex) {
        spans.add(TextSpan(
          text: text.substring(lastIndex, match.start),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1.18,
          ),
        ));
      }

      final mentionToken = match.group(0)!;
      final cleanUsername = mentionToken.substring(1).toLowerCase();

      // Check if this mention is active:
      // 1. If viewer is the AUTHOR of the post (A): ALWAYS active (cyan & clickable) so A can interact / message the tagged person.
      // 2. For other viewers:
      //    - If post is private: NEVER active for other viewers.
      //    - If post has explicit taggedUsernames list: active if cleanUsername is in taggedUsernames.
      //    - If older post without taggedUsernames: active if shared to feed (friends, close_friends, group).
      final isMentionActive = isAuthor ||
          (transaction.privacy != 'private' &&
              (transaction.taggedUsernames.isNotEmpty
                  ? transaction.taggedUsernames.contains(cleanUsername)
                  : true));

      if (isMentionActive) {
        spans.add(
          TextSpan(
            text: mentionToken,
            style: const TextStyle(
              color: Color(0xFF00E5FF),
              fontSize: 16,
              fontWeight: FontWeight.w900,
              height: 1.18,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () {
                HapticFeedback.lightImpact();
                _openMentionedUserProfile(context, cleanUsername);
              },
          ),
        );
      } else {
        // Plain text: NOT cyan, NOT bold, NOT clickable
        spans.add(
          TextSpan(
            text: mentionToken,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.18,
            ),
          ),
        );
      }

      lastIndex = match.end;
    }

    if (lastIndex < text.length) {
      spans.add(TextSpan(
        text: text.substring(lastIndex),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          height: 1.18,
        ),
      ));
    }

    return Text.rich(
      TextSpan(children: spans),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      softWrap: true,
    );
  }

  void _openMentionedUserProfile(BuildContext context, String username) async {
    final userRepo = context.read<UserRepository>();
    final user = await userRepo.findUserByUsername(username);

    if (!context.mounted) return;

    if (user != null) {
      _showMentionedUserSheet(context, user);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('@$username: ${context.l10n.noMatchingFriends}'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _showMentionedUserSheet(BuildContext context, UserModel user) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (bottomSheetContext) {
        return _MentionedUserProfileSheet(user: user);
      },
    );
  }

  Future<void> _showPostOptionsMenu(BuildContext context) async {
    final l10n = context.l10n;
    final isDark = AppColors.isDark(context);
    final isEn = context.read<ProfileController>().languageCode == 'en';

    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.white : Colors.black)
                        .withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                  ),
                ),
                const SizedBox(height: 16),
                if (transaction.isFailed) ...[
                  _FeedActionTile(
                    icon: Icons.replay_rounded,
                    title: isEn ? 'Retry upload' : 'Thử lại',
                    color: const Color(0xFFDC2626),
                    onTap: () => Navigator.pop(sheetContext, 'retry'),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                  _FeedActionTile(
                    icon: Icons.delete_outline_rounded,
                    title: isEn ? 'Delete failed post' : 'Xoá bài đăng',
                    color: AppColors.expense,
                    onTap: () => Navigator.pop(sheetContext, 'delete'),
                  ),
                ] else ...[
                  _FeedActionTile(
                    icon: Icons.edit_note_rounded,
                    title: l10n.editTransaction,
                    color: isDark ? Colors.white : const Color(0xFF111827),
                    onTap: () => Navigator.pop(sheetContext, 'edit'),
                  ),
                  _FeedActionTile(
                    icon: Icons.share_rounded,
                    title: l10n.share,
                    color: isDark ? Colors.white : const Color(0xFF111827),
                    onTap: () => Navigator.pop(sheetContext, 'share'),
                  ),
                  _FeedActionTile(
                    icon: Icons.download_rounded,
                    title: transaction.isVideo
                        ? l10n.momentViewerSaveVideo
                        : l10n.momentViewerSaveImage,
                    color: isDark ? Colors.white : const Color(0xFF111827),
                    onTap: () => Navigator.pop(sheetContext, 'save'),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                  _FeedActionTile(
                    icon: Icons.delete_outline_rounded,
                    title: l10n.momentViewerDeleteTransaction,
                    color: AppColors.expense,
                    onTap: () => Navigator.pop(sheetContext, 'delete'),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );

    if (!context.mounted || result == null) return;

    if (result == 'retry') {
      FailedPostService.instance.retryPost(context, transaction.id);
    } else if (result == 'edit') {
      await EditTransactionSheet.show(context, transaction: transaction);
    } else if (result == 'share') {
      _sharePost(context, transaction);
    } else if (result == 'save') {
      _savePostMedia(context);
    } else if (result == 'delete') {
      _deletePost(context);
    }
  }

  Future<void> _deletePost(BuildContext context) async {
    final l10n = context.l10n;
    final isEn = context.read<ProfileController>().languageCode == 'en';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.momentViewerDeleteConfirmTitle),
          content: Text(transaction.isFailed
              ? (isEn
                  ? 'Are you sure you want to delete this failed post and remove cached media?'
                  : 'Bạn có chắc muốn xoá bài viết này và xoá bộ nhớ tạm của ảnh?')
              : l10n.momentViewerDeleteConfirmMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                l10n.delete,
                style: const TextStyle(color: AppColors.expense),
              ),
            ),
          ],
        );
      },
    );

    if (confirm != true || !context.mounted) return;

    if (transaction.isFailed) {
      await FailedPostService.instance.deleteFailedPost(transaction.id);
      if (!context.mounted) return;
      context.read<FeedController>().removeDeletedTransaction(transaction.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: AppDurations.snackBar,
          content: Text(isEn ? 'Deleted post' : 'Đã xoá bài viết'),
        ),
      );
      return;
    }

    try {
      await context.read<TransactionRepository>().deleteTransaction(
            userId: transaction.userId,
            transactionId: transaction.id,
          );

      if (!context.mounted) return;

      context.read<FeedController>().removeDeletedTransaction(transaction.id);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: AppDurations.snackBar,
          content: Text(l10n.momentViewerDeleted),
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: AppDurations.snackBar,
          content: Text(l10n.momentViewerDeleteFailed),
        ),
      );
    }
  }

  Future<void> _savePostMedia(BuildContext context) async {
    final l10n = context.l10n;
    final url = transaction.isVideo
        ? transaction.playableVideoUrl
        : transaction.displayImageUrl;
    if (url.isEmpty ||
        (!url.startsWith('http://') && !url.startsWith('https://'))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: AppDurations.snackBar,
          content: Text(
            transaction.isVideo
                ? l10n.momentViewerVideoNoLink
                : l10n.momentViewerImageNoLink,
          ),
        ),
      );
      return;
    }

    try {
      final file = await DefaultCacheManager().getSingleFile(url);
      if (transaction.isVideo) {
        await Gal.putVideo(file.path);
      } else {
        await Gal.putImage(file.path);
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: AppDurations.snackBar,
          content: Text(
            transaction.isVideo
                ? l10n.momentViewerSaveVideoSuccess
                : l10n.momentViewerSaveImageSuccess,
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: AppDurations.snackBar,
          content: Text(
            transaction.isVideo
                ? l10n.momentViewerSaveVideoFailed
                : l10n.momentViewerSaveImageFailed,
          ),
        ),
      );
    }
  }
}

Future<void> _sharePost(
    BuildContext context, TransactionModel transaction) async {
  final l10n = context.l10n;
  final currency = context.read<ProfileController>().currency;
  final isContribution = transaction.isGroupContribution ||
      (transaction.privacy == 'group' &&
          (transaction.category == 'Quỹ nhóm' ||
              transaction.category == 'Group Fund'));
  final amountText = AppCurrencyFormatter.formatFromVnd(
    amountVnd: transaction.amount.abs(),
    currency: currency,
  );

  final privacyText = transaction.privacy == 'private'
      ? l10n.private
      : (transaction.privacy == 'close_friends'
          ? l10n.closeFriends
          : (transaction.privacy == 'group'
              ? (transaction.groupName ?? l10n.groupBadge)
              : l10n.everyone));

  final shareText = StringBuffer()
    ..writeln('Meme')
    ..writeln()
    ..writeln(l10n.shareType(isContribution
        ? l10n.groupFundDeposit
        : (transaction.type == 'expense' ? l10n.expense : l10n.income)))
    ..writeln(l10n.shareCategory(
        BudgetNameLocalizer.display(context, transaction.category)));

  if (transaction.amount != 0) {
    shareText.writeln(l10n.shareAmount(
        '${(isContribution ? '+' : (transaction.type == 'expense' ? '-' : '+'))}$amountText'));
  }

  final details = transaction.caption.trim().isNotEmpty
      ? transaction.caption.trim()
      : transaction.note.trim();
  if (details.isNotEmpty) {
    shareText.writeln(l10n.shareDetails(details));
  }

  shareText.writeln(l10n.sharePrivacy(privacyText));

  final text = shareText.toString().trim();
  final url = transaction.isVideo
      ? transaction.playableVideoUrl
      : transaction.displayImageUrl;

  try {
    if (url.startsWith('http://') || url.startsWith('https://')) {
      final file = await DefaultCacheManager().getSingleFile(url);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: text,
        ),
      );
    } else {
      await SharePlus.instance.share(
        ShareParams(text: text),
      );
    }
  } catch (_) {
    try {
      await SharePlus.instance.share(
        ShareParams(text: text),
      );
    } catch (_) {}
  }
}

class _FeedActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;

  const _FeedActionTile({
    required this.icon,
    required this.title,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);

    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: color,
                size: 20,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: color,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: color.withValues(alpha: 0.4),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _MentionedUserProfileSheet extends StatefulWidget {
  final UserModel user;

  const _MentionedUserProfileSheet({
    required this.user,
  });

  @override
  State<_MentionedUserProfileSheet> createState() =>
      _MentionedUserProfileSheetState();
}

class _MentionedUserProfileSheetState
    extends State<_MentionedUserProfileSheet> {
  bool _isLoading = true;
  bool _isFriend = false;
  bool _requestSent = false;
  bool _isActionBusy = false;

  @override
  void initState() {
    super.initState();
    _checkFriendship();
  }

  Future<void> _checkFriendship() async {
    final myUid = context.read<AuthController>().user?.uid;
    if (myUid == null || myUid == widget.user.uid) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      return;
    }

    final userRepo = context.read<UserRepository>();
    final isFriend = await userRepo.isFriendWith(myUid, widget.user.uid);
    final requestSent = isFriend
        ? false
        : await userRepo.hasSentFriendRequestTo(myUid, widget.user.uid);

    if (mounted) {
      setState(() {
        _isFriend = isFriend;
        _requestSent = requestSent;
        _isLoading = false;
      });
    }
  }

  Future<void> _handleSendFriendRequest() async {
    final myUid = context.read<AuthController>().user?.uid;
    if (myUid == null || _isActionBusy) return;

    setState(() {
      _isActionBusy = true;
    });

    final userRepo = context.read<UserRepository>();
    final result = await userRepo.sendFriendRequest(
      myUid: myUid,
      targetUser: widget.user,
    );

    if (mounted) {
      setState(() {
        _isActionBusy = false;
        if (result == 'auto_accepted') {
          _isFriend = true;
        } else if (result == null || result == 'Đã gửi lời mời trước đó') {
          _requestSent = true;
        }
      });

      if (result != null &&
          result != 'auto_accepted' &&
          result != 'Đã gửi lời mời trước đó') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: AppDurations.snackBar,
            content: Text(result),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final myUid = context.read<AuthController>().user?.uid;
    final isMe = myUid != null && myUid == widget.user.uid;
    final user = widget.user;

    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.card(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : Colors.black.withValues(alpha: 0.08),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Drag handle
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.white24 : Colors.black12,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),

            // Avatar with Frame
            AvatarWithFrame(
              accountId: user.uid,
              avatarUrl: user.avatarUrl,
              name: user.name,
              frameId: user.avatarFrame,
              size: 76,
            ),
            const SizedBox(height: 14),

            // Name
            Text(
              user.name.isNotEmpty ? user.name : user.username,
              style: TextStyle(
                color: isDark ? Colors.white : Colors.black,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),

            // @username
            Text(
              '@${user.username}',
              style: const TextStyle(
                color: Color(0xFF0099FF),
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),

            // Streak badge if > 0
            if (user.currentStreak > 0)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF9500).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                  border: Border.all(
                    color: const Color(0xFFFF9500).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      color: Color(0xFFFF9500),
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      context.l10n.streakDayCount(user.currentStreak),
                      style: const TextStyle(
                        color: Color(0xFFFF9500),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),

            // 3 CASES OF ACTION BUTTONS:
            // Case 1: If user is ME -> Show "(Bạn)" pill button
            if (isMe)
              Row(
                children: [
                  Expanded(
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.05),
                        borderRadius:
                            BorderRadius.circular(AppSizes.radiusPill),
                      ),
                      child: Text(
                        context.l10n.you,
                        style: TextStyle(
                          color: isDark ? Colors.white70 : Colors.black54,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Color(0xFF0099FF),
                    ),
                  ),
                ),
              )
            // Case 3: If user IS FRIEND -> Show Message Button
            else if (_isFriend)
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.pushNamed(
                          context,
                          RouteNames.chatConversation,
                          arguments: {'friend': user},
                        );
                      },
                      icon: const Icon(Icons.chat_bubble_rounded, size: 18),
                      label: Text(
                        context.l10n.messageFriend,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0099FF),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppSizes.radiusPill),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              )
            // Case 2: If user IS NOT FRIEND -> Show Add Friend button (or Request Sent if pending)
            else
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _requestSent || _isActionBusy
                          ? null
                          : _handleSendFriendRequest,
                      icon: _isActionBusy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              _requestSent
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.person_add_rounded,
                              size: 18,
                            ),
                      label: Text(
                        _requestSent
                            ? context.l10n.friendRequestSent
                            : context.l10n.addFriend,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _requestSent
                            ? (isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : Colors.black.withValues(alpha: 0.08))
                            : const Color(0xFF0099FF),
                        foregroundColor: _requestSent
                            ? (isDark ? Colors.white70 : Colors.black54)
                            : Colors.white,
                        disabledBackgroundColor: isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : Colors.black.withValues(alpha: 0.08),
                        disabledForegroundColor:
                            isDark ? Colors.white70 : Colors.black54,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppSizes.radiusPill),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _FeedMutedVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final String thumbnailUrl;
  final String category;
  final int? categoryIconCodePoint;
  final String? categoryColorHex;
  final bool isFrontCamera;
  final bool isActive;

  const _FeedMutedVideoPlayer({
    required this.videoUrl,
    required this.thumbnailUrl,
    required this.category,
    this.categoryIconCodePoint,
    this.categoryColorHex,
    this.isFrontCamera = false,
    this.isActive = true,
  });

  @override
  State<_FeedMutedVideoPlayer> createState() => _FeedMutedVideoPlayerState();
}

class _FeedMutedVideoPlayerState extends State<_FeedMutedVideoPlayer> {
  VideoPlayerController? _controller;
  bool _isReady = false;

  @override
  void initState() {
    super.initState();
    _setupVideo();
  }

  @override
  void didUpdateWidget(covariant _FeedMutedVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.videoUrl != widget.videoUrl) {
      _disposeVideo();
      _setupVideo();
    } else if (oldWidget.isActive != widget.isActive) {
      if (widget.isActive) {
        if (_controller != null && _controller!.value.isInitialized) {
          _controller!.play();
        }
      } else {
        _controller?.pause();
      }
    }
  }

  Future<void> _setupVideo() async {
    final url = widget.videoUrl.trim();
    if (url.isEmpty) return;

    try {
      final controller =
          await VideoCacheService.instance.createOptimizedController(
        url,
        looping: true,
        volume: 0,
      );

      if (!mounted) {
        controller.dispose();
        return;
      }

      _controller = controller;

      setState(() {
        _isReady = true;
      });

      if (widget.isActive) {
        await controller.play();
      }
    } catch (e) {
      debugPrint('Feed video init error: $e');
    }
  }

  void _disposeVideo() {
    _controller?.dispose();
    _controller = null;
    _isReady = false;
  }

  @override
  void dispose() {
    _disposeVideo();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    Widget? videoWidget;
    if (_isReady && controller != null && controller.value.isInitialized) {
      videoWidget = FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: controller.value.size.width,
          height: controller.value.size.height,
          child: VideoPlayer(controller),
        ),
      );

      if (widget.isFrontCamera) {
        videoWidget = Transform.flip(
          flipX: true,
          child: videoWidget,
        );
      }
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        TransactionMomentImage(
          imageUrl: widget.thumbnailUrl,
          category: widget.category,
          categoryIconCodePoint: widget.categoryIconCodePoint,
          categoryColorHex: widget.categoryColorHex,
          caption: null,
          fit: BoxFit.cover,
          borderRadius: BorderRadius.circular(56),
          isVideo: true,
          showVideoBadge: false,
        ),
        if (videoWidget != null)
          AnimatedOpacity(
            opacity: _isReady ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            child: videoWidget,
          ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.02),
            ),
          ),
        ),
      ],
    );
  }
}

class _UploaderInfo extends StatelessWidget {
  final UserModel? user;
  final String timeText;
  final _FeedPalette palette;
  final bool isPrivate;
  final bool isOwner;

  const _UploaderInfo({
    required this.user,
    required this.timeText,
    required this.palette,
    required this.isPrivate,
    required this.isOwner,
  });

  @override
  Widget build(BuildContext context) {
    final avatarUrl = user?.avatarUrl ?? '';

    final username = isOwner
        ? context.l10n.you
        : (user?.username.isNotEmpty == true
            ? user!.username
            : (user?.name ?? context.l10n.friendsTitle));

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (!isOwner) ...[
          AvatarWithFrame(
            accountId: user?.uid,
            avatarUrl: avatarUrl,
            name: user?.name,
            frameId: user?.avatarFrame,
            size: 36,
          ),
          const SizedBox(width: 10),
        ],
        Text(
          username,
          style: TextStyle(
            color: palette.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          timeText,
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 18,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (isPrivate) ...[
          const SizedBox(width: 10),
          Icon(
            Icons.lock_rounded,
            size: 17,
            color: palette.textSecondary,
          ),
        ],
      ],
    );
  }
}

class _FeedGalleryScreen extends StatelessWidget {
  final List<TransactionModel> transactions;
  final _FeedPalette palette;

  const _FeedGalleryScreen({
    required this.transactions,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final videoUrls = transactions
        .where((tx) => tx.isVideo && tx.playableVideoUrl.isNotEmpty)
        .map((tx) => tx.playableVideoUrl)
        .toList();
    if (videoUrls.isNotEmpty) {
      VideoCacheService.instance.preloadBatch(videoUrls);
    }

    final imageEntries = transactions.asMap().entries.toList();

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: imageEntries.isEmpty
                  ? Center(
                      child: Text(
                        context.l10n.noPhotosInFeed,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    )
                  : GridView.builder(
                      cacheExtent: 700,
                      padding: const EdgeInsets.fromLTRB(10, 86, 10, 24),
                      itemCount: imageEntries.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 7,
                        mainAxisSpacing: 7,
                        childAspectRatio: 1,
                      ),
                      itemBuilder: (context, gridIndex) {
                        final originalIndex = imageEntries[gridIndex].key;
                        final tx = imageEntries[gridIndex].value;

                        return RepaintBoundary(
                          child: GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              Navigator.pop(context, originalIndex);
                            },
                            child: ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppSizes.radiusMedium),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Positioned.fill(
                                    child: LayoutBuilder(
                                      builder: (context, constraints) {
                                        final size = constraints.maxWidth;

                                        return TransactionMomentImage(
                                          imageUrl: tx.displayImageUrl,
                                          category: tx.category,
                                          categoryIconCodePoint:
                                              tx.categoryIconCodePoint,
                                          categoryColorHex: tx.categoryColorHex,
                                          caption: null,
                                          width: size,
                                          height: size,
                                          fit: BoxFit.cover,
                                          borderRadius: BorderRadius.circular(
                                              AppSizes.radiusMedium),
                                          isVideo: tx.isVideo,
                                          showVideoBadge: false,
                                        );
                                      },
                                    ),
                                  ),
                                  Positioned.fill(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Colors.black
                                                .withValues(alpha: 0.02),
                                            Colors.transparent,
                                            Colors.black
                                                .withValues(alpha: 0.42),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (tx.caption.trim().isNotEmpty)
                                    Positioned(
                                      left: 8,
                                      right: 8,
                                      bottom: 8,
                                      child: Text(
                                        tx.caption.trim(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          shadows: [
                                            Shadow(
                                              color: Colors.black45,
                                              blurRadius: 6,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Positioned(
              top: 8,
              left: 18,
              right: 18,
              child: Row(
                children: [
                  AppBackButton(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.pop(context);
                    },
                  ),
                  const Spacer(),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: palette.pillBackground,
                          borderRadius:
                              BorderRadius.circular(AppSizes.radiusPill),
                          border: Border.all(color: palette.pillBorder),
                        ),
                        child: Text(
                          context.l10n.allPhotos,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(width: 56),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedPalette {
  final Color background;
  final Color topGradient;
  final Color bottomGradient;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color pillBackground;
  final Color pillBorder;
  final Color glassButton;
  final Color glassBorder;
  final Color imageFallback;
  final Color captionBackground;
  final Color avatarBackground;

  const _FeedPalette({
    required this.background,
    required this.topGradient,
    required this.bottomGradient,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.pillBackground,
    required this.pillBorder,
    required this.glassButton,
    required this.glassBorder,
    required this.imageFallback,
    required this.captionBackground,
    required this.avatarBackground,
  });

  factory _FeedPalette.of(BuildContext context) {
    final isDark = AppColors.isDark(context);

    if (isDark) {
      return _FeedPalette(
        background: AppColors.darkBackground,
        topGradient: const Color(0xFF141722),
        bottomGradient: AppColors.darkBackground,
        textPrimary: AppColors.darkTextPrimary,
        textSecondary: AppColors.darkTextSecondary,
        accent: AppColors.primaryBlue,
        pillBackground: Colors.white.withValues(alpha: 0.08),
        pillBorder: Colors.white.withValues(alpha: 0.05),
        glassButton: Colors.white.withValues(alpha: 0.08),
        glassBorder: Colors.white.withValues(alpha: 0.05),
        imageFallback: AppColors.darkSurface,
        captionBackground: const Color(0xFF8A4D16).withValues(alpha: 0.90),
        avatarBackground: Colors.white.withValues(alpha: 0.10),
      );
    }

    return _FeedPalette(
      background: AppColors.lightBackground,
      topGradient: const Color(0xFFF5F2F6),
      bottomGradient: AppColors.lightBackground,
      textPrimary: AppColors.lightTextPrimary,
      textSecondary: AppColors.lightTextSecondary,
      accent: AppColors.primaryBlue,
      pillBackground: Colors.white.withValues(alpha: 0.92),
      pillBorder: Colors.black.withValues(alpha: 0.06),
      glassButton: Colors.white.withValues(alpha: 0.92),
      glassBorder: Colors.black.withValues(alpha: 0.06),
      imageFallback: AppColors.lightSurface,
      captionBackground: const Color(0xFF8A4D16).withValues(alpha: 0.90),
      avatarBackground: Colors.black.withValues(alpha: 0.06),
    );
  }
}

class _FailedPostActionBar extends StatelessWidget {
  final TransactionModel transaction;
  final VoidCallback onRetry;
  final VoidCallback onDelete;

  const _FailedPostActionBar({
    super.key,
    required this.transaction,
    required this.onRetry,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isEn = context.watch<ProfileController>().languageCode == 'en';
    final retryText = isEn ? 'Retry' : 'Thử lại';
    final isDark = AppColors.isDark(context);

    return AnimatedBuilder(
      animation: FailedPostService.instance,
      builder: (context, _) {
        final isRetrying =
            FailedPostService.instance.isRetrying(transaction.id);

        if (isRetrying) {
          return SizedBox(
            height: 48,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isDark
                          ? Colors.white.withValues(alpha: 0.85)
                          : const Color(0xFF374151),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  isEn ? 'Sending...' : 'Đang gửi...',
                  style: TextStyle(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.90)
                        : const Color(0xFF1F2937),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          );
        }

        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            // 1. Red Pill "Thử lại" Button matching screenshot
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.mediumImpact();
                onRetry();
              },
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                decoration: BoxDecoration(
                  color: const Color(0xFFDC2626), // Saturated vibrant red
                  borderRadius: BorderRadius.circular(AppSizes.radiusPill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.replay_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      retryText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),

            // 2. Dark Circular Trash / Delete Button matching screenshot
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.lightImpact();
                onDelete();
              },
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                    width: 1,
                  ),
                ),
                child: const Center(
                  child: Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
