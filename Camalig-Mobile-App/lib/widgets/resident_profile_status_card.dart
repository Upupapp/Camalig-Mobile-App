import 'package:flutter/material.dart';
import '../models/resident_profile.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_button.dart';
import 'app_card.dart';
import 'menu_tile.dart';
import '../theme/app_typography.dart';
import '../l10n/tr.dart';

/// The Resident Profile status card — used identically on both the Home
/// screen and the Profile screen, reading the same ResidentProfile so the
/// two never show conflicting numbers (Section 12's "one shared source of
/// truth"). Renders one of four states: incomplete/draft, pending
/// verification, needs correction, or verified.
class ResidentProfileStatusCard extends StatelessWidget {
  final ResidentProfile profile;
  final VoidCallback onTap;

  /// The server's profile_completeness, the one figure the website shows too
  /// (20 Nov: the website said 75% where this card said 79%).
  final int? percent;

  const ResidentProfileStatusCard({super.key, required this.profile, required this.onTap, this.percent});

  @override
  Widget build(BuildContext context) {
    return switch (profile.status) {
      VerificationStatus.verified => _buildVerified(),
      VerificationStatus.pendingVerification => _buildPending(),
      VerificationStatus.needsCorrection => _buildNeedsCorrection(),
      VerificationStatus.draft || VerificationStatus.incomplete => _buildIncomplete(),
    };
  }

  Widget _buildIncomplete() {
    final pct = percent ?? profile.overallCompletionPercent;
    return AppCard(
      glass: true,
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _iconBadge(Icons.badge_outlined, AppColors.brand50, AppColors.brand600),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr('Resident Profile'),
                        style: TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                      ),
                    ),
                    Text(
                      '$pct%',
                      style: const TextStyle(fontSize: AppTextSize.helper, fontWeight: FontWeight.w700, color: AppColors.brand600),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  child: LinearProgressIndicator(
                    value: pct / 100,
                    minHeight: 6,
                    backgroundColor: AppColors.slate100,
                    valueColor: const AlwaysStoppedAnimation(AppColors.brand500),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  tr('Complete your resident and household information.'),
                  style: const TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted, height: 1.35),
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: pct == 0 ? tr('Complete Resident Profile') : tr('Continue Resident Profile'),
                  icon: Icons.arrow_forward_rounded,
                  iconTrailing: true,
                  size: AppButtonSize.sm,
                  onPressed: onTap,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPending() {
    return AppCard(
      glass: true,
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _iconBadge(Icons.hourglass_top_rounded, AppColors.amber50, AppColors.amber700),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Resident Profile'),
                  style: const TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const SizedBox(height: AppSpacing.xs),
                _pill('Pending LGU Verification', AppColors.amber50, AppColors.amber700),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  tr('Your submitted information is currently being reviewed.'),
                  style: const TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted, height: 1.35),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const ChevronBubble(),
        ],
      ),
    );
  }

  Widget _buildNeedsCorrection() {
    return AppCard(
      glass: true,
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _iconBadge(Icons.error_outline_rounded, AppColors.rose50, AppColors.rose600),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Resident Profile'),
                  style: const TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const SizedBox(height: AppSpacing.xs),
                _pill('Needs Correction', AppColors.rose50, AppColors.rose600),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  profile.correctionMessage ?? tr('Some information needs to be updated.'),
                  style: const TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted, height: 1.35),
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: tr('Update Information'),
                  size: AppButtonSize.sm,
                  variant: AppButtonVariant.danger,
                  onPressed: onTap,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerified() {
    return AppCard(
      glass: true,
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _iconBadge(Icons.verified_rounded, AppColors.emerald50, AppColors.emerald700),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr('Resident Profile'),
                  style: const TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                const SizedBox(height: AppSpacing.xs),
                _pill('Verified', AppColors.emerald50, AppColors.emerald700),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  tr('Your resident profile has been verified by Camalig LGU.'),
                  style: const TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted, height: 1.35),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const ChevronBubble(),
        ],
      ),
    );
  }

  Widget _iconBadge(IconData icon, Color bg, Color fg) {
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Icon(icon, size: 20, color: fg),
    );
  }

  Widget _pill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.full)),
      child: Text(
        label,
        style: TextStyle(fontSize: AppTextSize.fine, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
