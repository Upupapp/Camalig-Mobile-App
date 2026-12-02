import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/site_content_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../widgets/app_button.dart';
import '../../widgets/expandable_panel.dart';
import '../../widgets/subpage_chrome.dart';

import '../../l10n/tr.dart';
/// Terms and Conditions: the ones the Municipality publishes for web and
/// mobile alike (`GET /site-content/terms`, the web portal's
/// /citizen/legal/terms). Registration asks the resident to accept them, and
/// until now the app showed only a short summary of its own instead.
class TermsScreen extends StatefulWidget {
  const TermsScreen({super.key});

  @override
  State<TermsScreen> createState() => _TermsScreenState();
}

class _TermsScreenState extends State<TermsScreen> {
  PublishedDocument? _terms;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final terms = await SiteContentService.terms();
    if (!mounted) return;
    setState(() {
      _terms = terms;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final terms = _terms;
    final dates = [
      if (terms?.effectiveDate != null) 'Effective ${DateFormat('MMM d, yyyy').format(terms!.effectiveDate!)}',
      if (terms?.lastUpdated != null) 'Last updated ${DateFormat('MMM d, yyyy').format(terms!.lastUpdated!.toLocal())}',
    ];
    return Scaffold(
      appBar: CamaligAppBar(
        title: 'Terms and Conditions',
        subtitle: tr('The rules for using Camalig Mobile.'),
        bottom: dates.isEmpty ? null : _DatePills(dates),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xxxl),
          children: [
            if (!_loaded)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.xxxl),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (terms == null) ...[
              const Text(
                'The Terms and Conditions could not be loaded. Check your connection and try again.',
                style: AppTypography.helper,
              ),
              const SizedBox(height: AppSpacing.md),
              AppButton(label: tr('Try again'), variant: AppButtonVariant.secondary, onPressed: _load),
            ] else ...[
              if (terms.source == ContentSource.saved) ...[
                const _OfflineNote(
                  'Could not reach the server, so this is the copy saved on this phone. Pull down to try again.',
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              Text(terms.title, style: AppTypography.sectionTitle.copyWith(color: AppColors.navy900)),
              if (terms.intro != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(terms.intro!, style: AppTypography.body),
              ],
              const SizedBox(height: AppSpacing.xl),
              for (final section in terms.sections)
                ExpandablePanel(title: section.heading, child: Text(section.body, style: AppTypography.body)),
            ],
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
