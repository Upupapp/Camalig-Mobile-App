import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_card.dart';

/// The sidebar pages' shared look (2026-12-02 redesign, approved on the
/// design canvas): a deep green header with rounded lower corners, the title
/// and a short line on what the page is for; grouped white cards of rows,
/// each led by a coloured tile in the welcome screen's icon style.
///
/// [CamaligAppBar] is a real [AppBar]: the back button, tooltips and every
/// route behave as before, only the colours and shape change.
class CamaligAppBar extends StatelessWidget implements PreferredSizeWidget {
  const CamaligAppBar({super.key, required this.title, this.subtitle, this.actions, this.bottom, this.leading, this.titleWidget});

  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final Widget? leading;

  /// In place of the title text, where a screen draws its own (its text is
  /// still [title] for the semantics of the bar).
  final Widget? titleWidget;

  static const double _toolbar = 64;

  @override
  Size get preferredSize => Size.fromHeight(_toolbar + (bottom?.preferredSize.height ?? 0) + AppSpacing.sm);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      leading: leading,
      toolbarHeight: _toolbar,
      backgroundColor: AppColors.clear,
      foregroundColor: AppColors.surface,
      iconTheme: const IconThemeData(color: AppColors.surface),
      actionsIconTheme: const IconThemeData(color: AppColors.surface),
      systemOverlayStyle: SystemUiOverlayStyle.light,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(bottom: Radius.circular(AppRadius.lg))),
      clipBehavior: Clip.antiAlias,
      // SizedBox.expand: AppBar lays the flexible space out loosely, and a
      // DecoratedBox with no child shrinks to nothing - the header then
      // painted no green at all, leaving white type on the light page.
      flexibleSpace: const SizedBox.expand(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.navy950, AppColors.navy900, AppColors.navy700],
              stops: [0, 0.6, 1],
            ),
          ),
        ),
      ),
      titleSpacing: leading == null && !Navigator.of(context).canPop() ? AppSpacing.lg : 0,
      title: titleWidget ??
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.sectionTitle.copyWith(color: AppColors.surface)),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelText.copyWith(color: AppColors.brand200, fontWeight: FontWeight.w400),
                ),
            ],
          ),
      actions: actions,
      bottom: bottom == null
          ? const PreferredSize(preferredSize: Size.fromHeight(AppSpacing.sm), child: SizedBox(height: AppSpacing.sm))
          : PreferredSize(
              preferredSize: Size.fromHeight(bottom!.preferredSize.height + AppSpacing.sm),
              child: Column(children: [bottom!, const SizedBox(height: AppSpacing.sm)]),
            ),
    );
  }
}

/// A row's coloured tile: a rounded square in two shades of one palette
/// colour, a lit hairline and a soft sheen, the icon filled in a light ink.
class ColorTile extends StatelessWidget {
  const ColorTile({super.key, required this.icon, required this.colors, this.size = 36, this.radius = 12});

  final IconData icon;
  final TileColors colors;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [colors.from, colors.to]),
        border: Border.all(color: AppColors.surface.withValues(alpha: 0.16)),
        boxShadow: [BoxShadow(color: AppColors.navy900.withValues(alpha: 0.30), blurRadius: 12, offset: const Offset(0, 6), spreadRadius: -6)],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.center,
          colors: [AppColors.surface.withValues(alpha: 0.22), AppColors.surface.withValues(alpha: 0)],
        ),
      ),
      child: Icon(icon, size: size * 0.5, color: colors.ink),
    );
  }
}

/// The palette's tile colours, each a pair from one family and its ink.
class TileColors {
  const TileColors(this.from, this.to, this.ink);

  final Color from;
  final Color to;
  final Color ink;

  static const forest = TileColors(AppColors.navy700, AppColors.navy950, AppColors.gold400);
  static const copper = TileColors(AppColors.gold600, AppColors.gold700, AppColors.gold200);
  static const sage = TileColors(AppColors.brand400, AppColors.brand600, AppColors.surface);
  static const gold = TileColors(AppColors.gold300, AppColors.gold500, AppColors.navy900);
  static const pine = TileColors(AppColors.navy600, AppColors.navy800, AppColors.brand200);
  static const slate = TileColors(AppColors.slate500, AppColors.slate700, AppColors.surface);
  static const danger = TileColors(AppColors.rose500, AppColors.rose700, AppColors.surface);
}

/// A small capitals label over a group ("MY RECORDS").
class SectionEyebrow extends StatelessWidget {
  const SectionEyebrow(this.text, {super.key, this.padding = const EdgeInsets.fromLTRB(AppSpacing.xs, AppSpacing.xl, AppSpacing.xs, AppSpacing.sm)});

  final String text;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Text(text.toUpperCase(), style: AppTypography.eyebrow),
  );
}

/// Rows grouped in one white card, with hairlines between them.
class MenuGroupCard extends StatelessWidget {
  const MenuGroupCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: AppColors.slate100),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// One row of a [MenuGroupCard]: its tile, the label, and a chevron (or
/// [trailing]). [danger] draws it in red with no chevron (Sign Out).
class MenuGroupRow extends StatelessWidget {
  const MenuGroupRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.colors = TileColors.forest,
    this.subtitle,
    this.trailing,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback? onTap;
  final TileColors colors;
  final Widget? trailing;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
          child: Row(
            children: [
              ColorTile(icon: icon, colors: danger ? TileColors.danger : colors),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTypography.bodyText.copyWith(
                        fontWeight: FontWeight.w600,
                        color: danger ? AppColors.rose700 : AppColors.textPrimary,
                      ),
                    ),
                    if (subtitle != null) Text(subtitle!, style: AppTypography.helper),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: AppSpacing.sm), trailing!],
              if (trailing == null && !danger) const Icon(Icons.chevron_right_rounded, color: AppColors.slate400),
            ],
          ),
        ),
      ),
    );
  }
}
