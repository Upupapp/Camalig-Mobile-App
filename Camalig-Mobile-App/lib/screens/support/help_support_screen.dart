import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/citizen_session_service.dart';
import '../../services/site_content_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/phone_dial.dart';
import '../../utils/app_version.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/helpful_vote.dart';
import '../../widgets/subpage_chrome.dart';
import '../legal/privacy_policy_screen.dart';
import '../legal/terms_screen.dart';
import 'report_problem_screen.dart';
import 'support_tickets_screen.dart';

import '../../l10n/tr.dart';
/// Suporta, as the website's Help & Support page (citizen/help): FAQs,
/// Tutorials and Support. Every answer is the LGU's own, published in
/// Settings > Site Content, so the website and the app say the same thing
/// and the office corrects it in one place. The app used to carry its own
/// answers as well, and they drifted (a "simulated" face check long after it
/// was real; files the server does not accept); its phone troubleshooting now
/// lives in the FAQ under "Mobile app" (2026-10-22).
class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

enum _HelpTab { faqs, tutorials, support }

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  HelpContent? _content;
  _HelpTab _tab = _HelpTab.faqs;
  String _faqSearch = '';
  String? _faqCategory;
  String _tutorialSearch = '';
  String? _tutorialCategory;

  @override
  void initState() {
    super.initState();
    _loadContent();
  }

  Future<void> _loadContent() async {
    if (_content != null) setState(() => _content = null);
    final content = await SiteContentService.help();
    if (mounted) setState(() => _content = content);
  }

  bool _matches(String search, Iterable<String?> texts) {
    final q = search.trim().toLowerCase();
    return q.isEmpty || texts.whereType<String>().join(' ').toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final content = _content;
    // The Tutorials tab shows only while a tutorial has something behind it.
    final tabs = [_HelpTab.faqs, if (content?.tutorials.isNotEmpty ?? false) _HelpTab.tutorials, _HelpTab.support];
    final tab = tabs.contains(_tab) ? _tab : _HelpTab.faqs;
    return Scaffold(
      appBar: CamaligAppBar(
        title: 'Suporta',
        subtitle: 'FAQs, tutorials, and support from the ICT Office.',
        bottom: _HeaderTabs(
          labels: [
            for (final t in tabs)
              switch (t) {
                _HelpTab.faqs => tr('FAQs'),
                _HelpTab.tutorials => tr('Tutorials'),
                _HelpTab.support => tr('Support'),
              },
          ],
          selectedIndex: tabs.indexOf(tab),
          onChanged: (i) => setState(() => _tab = tabs[i]),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xxxl),
        children: [
          ...switch (tab) {
            _HelpTab.faqs => _faqs(context, content),
            _HelpTab.tutorials => _tutorials(content!),
            _HelpTab.support => _support(context, content),
          },
        ],
      ),
    );
  }

  /// A search box, the categories the LGU used, the count, and the answers.
  List<Widget> _faqs(BuildContext context, HelpContent? content) {
    if (content == null) {
      return const [
        Padding(padding: EdgeInsets.all(AppSpacing.xxl), child: Center(child: CircularProgressIndicator())),
      ];
    }
    if (content.faqsFailed) {
      return [
        EmptyState(
          icon: Icons.cloud_off_rounded,
          title: tr('Could not load'),
          description: tr('Could not load the FAQs.'),
          action: AppButton(label: tr('Try again'), variant: AppButtonVariant.secondary, onPressed: _loadContent),
        ),
      ];
    }
    final categories = {for (final f in content.faqs) ?f.category}.toList();
    final shown = [
      for (final f in content.faqs)
        if ((_faqCategory == null || f.category == _faqCategory) && _matches(_faqSearch, [f.question, f.answer])) f,
    ];
    final signedIn = context.watch<CitizenSessionService>().account != null;
    return [
      AppTextField(hintText: tr('Search FAQs...'), icon: Icons.search_rounded, onChanged: (v) => setState(() => _faqSearch = v)),
      const SizedBox(height: AppSpacing.md),
      _CategoryChips(
        categories: categories,
        selected: _faqCategory,
        onSelected: (c) => setState(() => _faqCategory = c),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text('${shown.length} ${shown.length == 1 ? 'result' : 'results'}', style: AppTypography.fine.copyWith(color: AppColors.textMuted)),
      const SizedBox(height: AppSpacing.sm),
      if (shown.isEmpty)
        EmptyState(
          icon: Icons.help_outline_rounded,
          title: content.faqs.isEmpty
              ? 'No FAQs are published yet. Report a problem if you need help.'
              : 'No FAQs match your search.',
        )
      else
        MenuGroupCard(
          children: [
            for (final faq in shown)
              _FaqItem(
                key: ValueKey('faq-${faq.key}'),
                question: faq.question,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(faq.answer, style: AppTypography.helper.copyWith(color: AppColors.slate700)),
                    // Signed in only: the server counts one answer per resident.
                    if (signedIn) HelpfulVote(docKey: 'faqs', item: faq.key),
                  ],
                ),
              ),
          ],
        ),
    ];
  }

  List<Widget> _tutorials(HelpContent content) {
    final categories = {for (final t in content.tutorials) ?t.category}.toList();
    final shown = [
      for (final t in content.tutorials)
        if ((_tutorialCategory == null || t.category == _tutorialCategory) &&
            _matches(_tutorialSearch, [t.title, t.description, t.category]))
          t,
    ];
    return [
      AppTextField(
        hintText: tr('Search tutorials...'),
        icon: Icons.search_rounded,
        onChanged: (v) => setState(() => _tutorialSearch = v),
      ),
      const SizedBox(height: AppSpacing.md),
      _CategoryChips(
        categories: categories,
        selected: _tutorialCategory,
        onSelected: (c) => setState(() => _tutorialCategory = c),
      ),
      const SizedBox(height: AppSpacing.sm),
      Text('${shown.length} ${shown.length == 1 ? 'result' : 'results'}', style: AppTypography.fine.copyWith(color: AppColors.textMuted)),
      const SizedBox(height: AppSpacing.sm),
      if (shown.isEmpty)
        EmptyState(icon: Icons.school_outlined, title: tr('No tutorials match your search.'))
      else
        MenuGroupCard(
          children: [
            for (final t in shown)
              InkWell(
                onTap: t.link == null
                    ? null
                    : () {
                        final uri = Uri.tryParse(t.link!);
                        if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
                      },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 64),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ColorTile(
                          icon: t.link == null ? Icons.article_rounded : Icons.play_arrow_rounded,
                          colors: t.link == null ? TileColors.copper : TileColors.forest,
                          size: AppSizes.minTouchTarget,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (t.category != null)
                                Text(t.category!, style: AppTypography.fine.copyWith(color: AppColors.textMuted)),
                              Text(t.title, style: AppTypography.bodyMedium.copyWith(color: AppColors.navy900, fontWeight: FontWeight.w700)),
                              if (t.description != null) ...[
                                const SizedBox(height: AppSpacing.xs),
                                Text(t.description!, style: AppTypography.helper),
                              ],
                            ],
                          ),
                        ),
                        if (t.duration != null) ...[
                          const SizedBox(width: AppSpacing.sm),
                          Text(t.duration!, style: AppTypography.fine.copyWith(color: AppColors.textMuted)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
    ];
  }

  /// The website's Support tab: report a problem; the tickets so far; then
  /// how to reach the office. The "Report an incident" card was removed
  /// (owner, 2026-11-06): incidents belong to Emergency / Sakuna, not
  /// Support. The website drops it too.
  List<Widget> _support(BuildContext context, HelpContent? content) {
    final signedIn = context.watch<CitizenSessionService>().isSignedIn;
    return [
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _LinkCard(
                icon: Icons.flag_rounded,
                tint: AppColors.rose50,
                border: AppColors.rose500.withValues(alpha: 0.35),
                tile: TileColors.danger,
                ink: AppColors.rose700,
                label: tr('Report a Problem'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ReportProblemScreen())),
              ),
            ),
            if (signedIn) ...[
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _LinkCard(
                  icon: Icons.confirmation_number_rounded,
                  tint: AppColors.surface,
                  border: AppColors.slate200,
                  tile: TileColors.forest,
                  ink: AppColors.navy900,
                  label: tr('My Support Tickets'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SupportTicketsScreen())),
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Municipality of Camalig Support', style: AppTypography.cardHeading.copyWith(color: AppColors.navy900)),
            const SizedBox(height: AppSpacing.md),
            if (content == null)
              const Text('Loading contact details…', style: AppTypography.helper)
            else if (content.channels.isEmpty && content.officeHours == null)
              Row(
                children: [
                  const Expanded(child: Text('Contact details could not be loaded.', style: AppTypography.helper)),
                  TextButton(onPressed: _loadContent, child: Text(tr('Try again'))),
                ],
              )
            else ...[
              for (final (i, c) in content.channels.indexed)
                _ContactRow(
                  icon: _channelIcon(c.key),
                  label: c.label,
                  value: c.value,
                  onTap: _channelAction(c),
                  divided: i > 0,
                ),
              if (content.officeHours != null)
                _ContactRow(
                  icon: Icons.schedule_rounded,
                  label: tr('Office Hours'),
                  value: content.officeHours!,
                  divided: content.channels.isNotEmpty,
                ),
            ],
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.xxl),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen())),
            child: Text(tr('Privacy Policy'), style: AppTypography.helper.copyWith(fontWeight: FontWeight.w600, color: AppColors.brand600)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TermsScreen())),
            child: Text(
              'Terms and Conditions',
              style: AppTypography.helper.copyWith(fontWeight: FontWeight.w600, color: AppColors.brand600),
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.xs),
      Center(
        child: Text('Camalig Mobile — Version $appVersion', style: AppTypography.fine.copyWith(color: AppColors.textMuted)),
      ),
    ];
  }
}

/// "All" and each category, as the website's filter row.
class _CategoryChips extends StatelessWidget {
  const _CategoryChips({required this.categories, required this.selected, required this.onSelected});

  final List<String> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final c in [null, ...categories]) ...[
            ChoiceChip(
              label: Text(c ?? 'All'),
              selected: selected == c,
              showCheckmark: false,
              selectedColor: AppColors.navy900,
              backgroundColor: AppColors.surface,
              side: BorderSide(color: selected == c ? AppColors.navy900 : AppColors.slate200),
              shape: const StadiumBorder(),
              labelStyle: AppTypography.labelText.copyWith(
                color: selected == c ? AppColors.surface : AppColors.slate700,
              ),
              onSelected: (_) => onSelected(c),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

/// One of the Support tab's two cards: a tile, then the label under it.
class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.icon,
    required this.tint,
    required this.border,
    required this.tile,
    required this.ink,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color tint;
  final Color border;
  final TileColors tile;
  final Color ink;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.xl);
    return Material(
      color: tint,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ColorTile(icon: icon, colors: tile, size: AppSizes.minTouchTarget, radius: 14),
              const SizedBox(height: AppSpacing.md),
              Text(label, style: AppTypography.bodyText.copyWith(fontWeight: FontWeight.w700, color: ink)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A header tab, white on the green header, underlined in gold when chosen.
class _HeaderTabs extends StatelessWidget implements PreferredSizeWidget {
  const _HeaderTabs({required this.labels, required this.selectedIndex, required this.onChanged});

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Size get preferredSize => const Size.fromHeight(AppSizes.buttonHeightLg);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      // Never scrolled (a second scrollable would confuse the page's own):
      // a label too wide for a narrow phone is shortened instead.
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.lg),
            Flexible(
              child: Semantics(
                selected: i == selectedIndex,
                button: true,
                child: InkWell(
                  onTap: () => onChanged(i),
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: AppSizes.buttonHeightLg,
                      minWidth: AppSizes.minTouchTarget,
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: i == selectedIndex ? AppColors.gold500 : AppColors.clear, width: 3),
                      ),
                    ),
                    child: Text(
                      labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyText.copyWith(
                        color: i == selectedIndex ? AppColors.surface : AppColors.brand200,
                        fontWeight: i == selectedIndex ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One FAQ: the question, a + or −, and the answer under it when open.
class _FaqItem extends StatefulWidget {
  const _FaqItem({super.key, required this.question, required this.child});

  final String question;
  final Widget child;

  @override
  State<_FaqItem> createState() => _FaqItemState();
}

class _FaqItemState extends State<_FaqItem> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.question,
                        style: AppTypography.bodyText.copyWith(fontWeight: FontWeight.w600, color: AppColors.navy900),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Icon(_open ? Icons.remove_rounded : Icons.add_rounded, color: AppColors.brand600, size: AppSizes.iconBase),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox(width: double.infinity, height: 0),
          secondChild: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
            child: widget.child,
          ),
          crossFadeState: _open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 180),
          sizeCurve: Curves.easeOut,
        ),
      ],
    );
  }
}

IconData _channelIcon(String key) => switch (key) {
  'phone' => Icons.call_outlined,
  'email' => Icons.mail_outline_rounded,
  'visit' => Icons.apartment_outlined,
  _ => Icons.info_outline_rounded,
};

/// A phone channel dials, an email channel opens the mail app; a place to
/// visit is only read.
VoidCallback? _channelAction(SupportChannel c) {
  final Uri? uri = switch (c.key) {
    'phone' => dialUri(c.value),
    'email' => Uri(scheme: 'mailto', path: c.value),
    _ => null,
  };
  return uri == null ? null : () => launchUrl(uri);
}

/// A way to reach the office: a round icon, what it is, and the detail.
/// A phone or email row is a button, its icon filled.
class _ContactRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool divided;
  const _ContactRow({required this.icon, required this.label, required this.value, this.onTap, this.divided = false});

  @override
  Widget build(BuildContext context) {
    final active = onTap != null;
    final row = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        border: divided ? const Border(top: BorderSide(color: AppColors.slate100)) : null,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: active ? AppColors.brand600 : AppColors.brand50, shape: BoxShape.circle),
            child: Icon(icon, size: AppSizes.iconSm, color: active ? AppColors.surface : AppColors.navy900),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTypography.fine.copyWith(color: AppColors.textMuted)),
                Text(
                  value,
                  style: AppTypography.bodyText.copyWith(
                    fontWeight: FontWeight.w600,
                    color: active ? AppColors.brand700 : AppColors.navy900,
                  ),
                ),
              ],
            ),
          ),
          if (active) const Icon(Icons.chevron_right_rounded, color: AppColors.slate400),
        ],
      ),
    );
    return active ? InkWell(onTap: onTap, child: row) : row;
  }
}
