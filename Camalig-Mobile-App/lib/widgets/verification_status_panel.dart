import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_status.dart';
import 'app_button.dart';
import 'app_card.dart';
import 'status_chip.dart';
import '../theme/app_typography.dart';

import '../l10n/tr.dart';
/// Explains an account's verification state in plain language, not just a
/// status label — Section 10's "the mobile user should clearly understand
/// what they need to do next." Reuses the same universal AppStatus
/// vocabulary as service requests (see theme/app_status.dart) rather than
/// a parallel enum, so `account.status` is the one place this ever reads
/// from. Used on the Profile screen and at the end of the registration
/// wizard.
class VerificationStatusPanel extends StatelessWidget {
  final AppStatus status;
  final VoidCallback? onAction;

  /// The identity is not verified yet (2026-10-09): the LGU reviews residency
  /// only after it is, so "no action needed" would be untrue.
  final bool waitingOnIdentity;

  /// Approved, but the LGU revoked the identity check (bug hunt 25 Nov, #6):
  /// requests are paused, so "full access" would be untrue.
  final bool identityRevoked;

  const VerificationStatusPanel({super.key, required this.status, this.onAction, this.waitingOnIdentity = false, this.identityRevoked = false});

  bool get _paused => status == AppStatus.approved && identityRevoked;

  IconData get _icon => switch (status) {
    _ when _paused => Icons.pause_circle_outline_rounded,
    AppStatus.approved => Icons.verified_rounded,
    AppStatus.rejected => Icons.error_outline_rounded,
    AppStatus.underVerification => Icons.fact_check_outlined,
    _ => Icons.hourglass_top_rounded,
  };

  String get _explanation => switch (status) {
    AppStatus.pendingReview || AppStatus.rejected when waitingOnIdentity =>
      tr('Camalig LGU reviews your residency once your identity is verified: with the ID check below, or by LGU staff using your valid ID.'),
    AppStatus.pendingReview =>
      tr('Camalig LGU is reviewing your submitted information. This usually takes 1–3 business days — no action needed from you right now.'),
    AppStatus.underVerification =>
      tr('Some of your details need a closer look from Camalig LGU staff. No action needed from you right now.'),
    _ when _paused =>
      tr('Your account is still approved, but the LGU revoked your ID check. Send a new valid ID to make requests again.'),
    AppStatus.approved => tr('Your account has been verified. You now have full access to Camalig mobile services.'),
    // Not "wait": a rejected account, or one whose approval was withdrawn,
    // sends a new ID (#6), as the website says.
    AppStatus.rejected => tr('Send a new valid ID from your profile, or visit your barangay office.'),
    _ => tr('Complete your registration to begin the verification process.'),
  };

  String? get _actionLabel => switch (status) {
    _ when _paused => tr('Send a New ID'),
    AppStatus.rejected => tr('Send a New ID'),
    AppStatus.draft => tr('Continue Registration'),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final actionLabel = _actionLabel;
    return AppCard(
      glass: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: status.style.background, borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Icon(_icon, size: 19, color: status.style.foreground),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Account Verification'),
                      style: TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    // StatusChip and this title never share a Row: the
                    // longest AppStatus label ("Under Verification") next
                    // to a title in the same Row is exactly the pattern
                    // that caused repeated RenderFlex overflows elsewhere
                    // in this app (a non-flex StatusChip sibling of an
                    // Expanded title gets measured at its unconstrained
                    // natural width). Each on its own line sidesteps it
                    // entirely rather than relying on Flexible tricks.
                    Align(
                      alignment: Alignment.centerLeft,
                      child: StatusChip(status: status),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(_explanation, style: const TextStyle(fontSize: AppTextSize.helper, color: AppColors.textMuted, height: 1.4)),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: actionLabel,
              variant: status == AppStatus.rejected ? AppButtonVariant.danger : AppButtonVariant.primary,
              size: AppButtonSize.sm,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}
