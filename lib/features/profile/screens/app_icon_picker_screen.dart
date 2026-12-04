import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/extensions/localization_extension.dart';
import '../../../core/services/app_icon_service.dart';
import '../../../core/widgets/app_back_button.dart';

class AppIconPickerScreen extends StatefulWidget {
  const AppIconPickerScreen({super.key});

  @override
  State<AppIconPickerScreen> createState() => _AppIconPickerScreenState();
}

class _AppIconPickerScreenState extends State<AppIconPickerScreen> {
  final ScrollController _scrollController = ScrollController();
  String _currentIcon = 'default';
  bool _isLoading = true;
  bool _isSwitching = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentIcon();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentIcon() async {
    final icon = await AppIconService.getCurrentIcon();
    if (mounted) {
      setState(() {
        _currentIcon = icon;
        _isLoading = false;
      });
    }
  }

  Future<void> _selectIcon(AppIconOption option) async {
    if (_currentIcon == option.id || _isSwitching) return;

    setState(() {
      _isSwitching = true;
    });

    HapticFeedback.mediumImpact();

    final success = await AppIconService.setAppIcon(option.id);

    if (!mounted) return;

    setState(() {
      if (success) {
        _currentIcon = option.id;
      }
      _isSwitching = false;
    });

    final iconName = option.getName(context);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.appIconChangedSuccess(iconName),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          backgroundColor: AppColors.primaryBlue,
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.appIconChangeFailed,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          backgroundColor: AppColors.expense,
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final textPrimary = AppColors.textPrimary(context);
    final l10n = context.l10n;

    return Scaffold(
      backgroundColor: AppColors.background(context),
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            // Scrollable GridView underneath the floating header
            Positioned.fill(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final isSmall = width < 370;
                        return GridView.builder(
                          controller: _scrollController,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(
                            AppSizes.pagePadding,
                            68,
                            AppSizes.pagePadding,
                            32,
                          ),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 8,
                            mainAxisSpacing: 8,
                            mainAxisExtent: (isSmall ? 70 : 80) +
                                MediaQuery.textScalerOf(context).scale(14) *
                                    2.6,
                          ),
                          itemCount: AppIconService.availableIcons.length,
                          itemBuilder: (context, index) {
                            final option = AppIconService.availableIcons[index];
                            final isSelected = _currentIcon == option.id;

                            return _IconGridCard(
                              option: option,
                              isSelected: isSelected,
                              isDark: isDark,
                              isSmall: isSmall,
                              textPrimary: textPrimary,
                              onTap: () => _selectIcon(option),
                            );
                          },
                        );
                      },
                    ),
            ),

            // Floating Transparent Header
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.pagePadding,
                  12,
                  AppSizes.pagePadding,
                  12,
                ),
                child: Row(
                  children: [
                    const AppBackButton(),
                    const SizedBox(width: 14),
                    Expanded(
                      child: AnimatedBuilder(
                        animation: _scrollController,
                        builder: (context, child) {
                          final offset = _scrollController.hasClients
                              ? _scrollController.offset
                              : 0.0;
                          final titleOpacity =
                              (1.0 - (offset / 80.0)).clamp(0.0, 1.0);
                          return Opacity(
                            opacity: titleOpacity,
                            child: child,
                          );
                        },
                        child: Text(
                          l10n.appIcon,
                          style: AppTextStyles.pageTitle(context).copyWith(
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconGridCard extends StatelessWidget {
  final AppIconOption option;
  final bool isSelected;
  final bool isDark;
  final bool isSmall;
  final Color textPrimary;
  final VoidCallback onTap;

  const _IconGridCard({
    required this.option,
    required this.isSelected,
    required this.isDark,
    this.isSmall = false,
    required this.textPrimary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final iconBoxSize = isSmall ? 50.0 : 60.0;

    return Semantics(
        selected: isSelected,
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(
              horizontal: 4,
              vertical: 5,
            ),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1B1E2B) : AppColors.card(context),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isSelected
                    ? AppColors.primaryBlue
                    : AppColors.border(context),
                width: isSelected ? 2.2 : 1.1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Preview of Icon Image
                Container(
                  width: iconBoxSize,
                  height: iconBoxSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset(
                      option.assetPath,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),

                const SizedBox(height: 5),

                // Icon Name
                Text(
                  option.getName(context).replaceFirst(
                      RegExp(r'^meme\s+', caseSensitive: false), ''),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
        ));
  }
}
