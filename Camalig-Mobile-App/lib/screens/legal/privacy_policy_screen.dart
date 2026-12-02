import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../services/citizen_session_service.dart';
import '../../services/site_content_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../widgets/app_button.dart';
import '../../widgets/expandable_panel.dart';
import '../../widgets/subpage_chrome.dart';
import '../profile/data_requests_screen.dart';

import '../../l10n/tr.dart';
/// Privacy Policy — the one the Municipality publishes for the whole
/// platform (web and mobile) from the Web Admin's Settings > Site Content,
/// read from `GET /site-content/privacy`.
///
/// Until 2026-09-28 this screen carried its own text, written when the app
/// had no backend: it said the app connected to no server and left the
/// effective date and the privacy contact as placeholders for the
/// Municipality to fill in. The
/// Municipality had already published all three. Now the text, the date and
/// the contact details are theirs, and change when they publish.
///
/// It never waits on the network: the bundled version 1 shows at once and is
/// replaced by the saved or live copy as soon as one arrives.
class PrivacyPolicyScreen extends StatefulWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  State<PrivacyPolicyScreen> createState() => _PrivacyPolicyScreenState();
}

class _PrivacyPolicyScreenState extends State<PrivacyPolicyScreen> {
  PublishedDocument _policy = SiteContentService.bundledPrivacyPolicyDocument;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final policy = await SiteContentService.privacyPolicy();
    if (!mounted) return;
    setState(() {
      _policy = policy;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final policy = _policy;
    final signedIn = context.watch<CitizenSessionService>().isSignedIn;
    final dates = [
      // As the website: when it took effect and when it was last changed.
      if (policy.effectiveDate != null) 'Effective ${DateFormat('MMM d, yyyy').format(policy.effectiveDate!)}',
      if (policy.lastUpdated != null) 'Last updated ${DateFormat('MMM d, yyyy').format(policy.lastUpdated!.toLocal())}',
    ];
    return Scaffold(
      appBar: CamaligAppBar(
        title: tr('Privacy Policy'),
        subtitle: 'Learn how Camalig Mobile handles and protects your information.',
        bottom: dates.isEmpty ? null : _DatePills(dates),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xxxl),
          children: [
            if (_loaded && policy.source != ContentSource.live) ...[
              _OfflineNote(
                policy.source == ContentSource.saved
                    ? 'Could not reach the server, so this is the copy saved on this phone. Pull down to try again.'
                    : 'Could not reach the server, so this is the version included with the app. Pull down to try again.',
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            // What a resident can do comes first.
            if (signedIn) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.brand50,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  border: Border.all(color: AppColors.brand200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ColorTile(icon: Icons.shield_rounded, colors: TileColors.forest, size: AppSizes.minTouchTarget, radius: 14),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Your privacy rights', style: AppTypography.cardHeading.copyWith(color: AppColors.navy900)),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Ask the Municipality to show, correct, delete or give you a copy of the information it holds about you.',
                                style: AppTypography.helper.copyWith(color: AppColors.slate700),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppButton(
                      label: 'Make a Data Request',
                      fullWidth: true,
                      onPressed: () =>
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DataRequestsScreen())),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            if (policy.intro != null) ...[
              Text(policy.intro!, style: AppTypography.body),
              const SizedBox(height: AppSpacing.xl),
            ],
            for (final section in policy.sections)
              ExpandablePanel(
                title: section.heading,
                child: Text(section.body, style: AppTypography.body),
              ),
          ],
        ),
      ),
    );
  }
}

/// The dates, as small pills on the green header.
class _DatePills extends StatelessWidget implements PreferredSizeWidget {
  const _DatePills(this.dates);

  final List<String> dates;

  @override
  Size get preferredSize => const Size.fromHeight(36);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Align(
        alignment: Alignment.centerLeft,
        // Scaled down, never scrolled, if a large text size makes them too
        // wide: a second scrollable would confuse the page's own.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              for (var i = 0; i < dates.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(color: AppColors.surface.withValues(alpha: 0.2)),
                  ),
                  child: Text(dates[i], style: AppTypography.labelText.copyWith(color: AppColors.surface)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Shown when the text is not the live one.
class _OfflineNote extends StatelessWidget {
  const _OfflineNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
      decoration: BoxDecoration(color: AppColors.gold50, borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.cloud_off_rounded, size: AppSizes.iconSm, color: AppColors.gold700),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(text, style: AppTypography.helper.copyWith(color: AppColors.gold700))),
        ],
      ),
    );
  }
}
