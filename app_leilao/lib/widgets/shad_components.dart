import 'package:flutter/material.dart';
import '../constants/colors.dart';

enum ShadBadgeVariant { defaultVariant, secondary, outline, destructive, success, warning }

class ShadBadge extends StatelessWidget {
  final Widget child;
  final ShadBadgeVariant variant;
  final EdgeInsetsGeometry? padding;

  const ShadBadge({
    super.key,
    required this.child,
    this.variant = ShadBadgeVariant.defaultVariant,
    this.padding,
  });

  const ShadBadge.secondary({super.key, required this.child, this.padding})
      : variant = ShadBadgeVariant.secondary;
  const ShadBadge.outline({super.key, required this.child, this.padding})
      : variant = ShadBadgeVariant.outline;
  const ShadBadge.destructive({super.key, required this.child, this.padding})
      : variant = ShadBadgeVariant.destructive;
  const ShadBadge.success({super.key, required this.child, this.padding})
      : variant = ShadBadgeVariant.success;
  const ShadBadge.warning({super.key, required this.child, this.padding})
      : variant = ShadBadgeVariant.warning;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    Color bg;
    Color border;
    Color fg;

    switch (variant) {
      case ShadBadgeVariant.secondary:
        bg = AppColors.elevatedOf(context);
        border = AppColors.borderOf(context);
        fg = AppColors.textMutedOf(context);
        break;
      case ShadBadgeVariant.outline:
        bg = Colors.transparent;
        border = AppColors.borderSubtleOf(context);
        fg = AppColors.textMainOf(context);
        break;
      case ShadBadgeVariant.destructive:
        bg = isDark ? AppColors.discountBg : AppColors.discount.withOpacity(0.1);
        border = AppColors.discount.withOpacity(0.35);
        fg = isDark ? AppColors.discountLight : AppColors.discount;
        break;
      case ShadBadgeVariant.success:
        bg = isDark ? AppColors.successBg : AppColors.success.withOpacity(0.1);
        border = AppColors.success.withOpacity(0.35);
        fg = isDark ? AppColors.successLight : AppColors.success;
        break;
      case ShadBadgeVariant.warning:
        bg = isDark ? AppColors.warningBg : AppColors.warning.withOpacity(0.1);
        border = AppColors.warning.withOpacity(0.35);
        fg = isDark ? AppColors.warningLight : AppColors.warning;
        break;
      case ShadBadgeVariant.defaultVariant:
        bg = AppColors.brand.withOpacity(isDark ? 0.16 : 0.1);
        border = AppColors.brand.withOpacity(0.3);
        fg = isDark ? AppColors.brandLight : AppColors.brand;
        break;
    }

    return Container(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border, width: 0.9),
      ),
      child: DefaultTextStyle(
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.1),
        child: child,
      ),
    );
  }
}

class ShadCard extends StatelessWidget {
  final Widget? header;
  final Widget? content;
  final Widget? footer;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? borderColor;

  const ShadCard({
    super.key,
    this.header,
    this.content,
    this.footer,
    this.padding,
    this.onTap,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor ?? AppColors.borderOf(context), width: 1),
      ),
      padding: padding ?? const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (header != null) header!,
          if (header != null && content != null) const SizedBox(height: 10),
          if (content != null) content!,
          if (footer != null) const SizedBox(height: 10),
          if (footer != null) footer!,
        ],
      ),
    );

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: card,
      );
    }
    return card;
  }
}

enum ShadButtonVariant { primary, outline, ghost, destructive, success }

class ShadButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final ShadButtonVariant variant;
  final EdgeInsetsGeometry? padding;
  final double? height;

  const ShadButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.variant = ShadButtonVariant.primary,
    this.padding,
    this.height,
  });

  const ShadButton.outline({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.padding,
    this.height,
  }) : variant = ShadButtonVariant.outline;

  const ShadButton.destructive({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.padding,
    this.height,
  }) : variant = ShadButtonVariant.destructive;

  const ShadButton.success({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.padding,
    this.height,
  }) : variant = ShadButtonVariant.success;

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    BorderSide? border;

    switch (variant) {
      case ShadButtonVariant.outline:
        bg = Colors.transparent;
        fg = AppColors.textMainOf(context);
        border = BorderSide(color: AppColors.borderSubtleOf(context), width: 1);
        break;
      case ShadButtonVariant.ghost:
        bg = Colors.transparent;
        fg = AppColors.textMutedOf(context);
        border = null;
        break;
      case ShadButtonVariant.destructive:
        bg = AppColors.discount;
        fg = Colors.white;
        border = null;
        break;
      case ShadButtonVariant.success:
        bg = AppColors.success;
        fg = Colors.white;
        border = null;
        break;
      case ShadButtonVariant.primary:
        bg = AppColors.brand;
        fg = Colors.white;
        border = null;
        break;
    }

    return SizedBox(
      height: height ?? 40,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: padding ?? const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: border ?? BorderSide.none,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[icon!, const SizedBox(width: 6)],
            Flexible(child: child),
          ],
        ),
      ),
    );
  }
}
