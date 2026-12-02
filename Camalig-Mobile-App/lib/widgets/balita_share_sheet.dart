import 'package:flutter/material.dart';
import '../theme/app_elevation.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_client.dart';
import '../models/announcement.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_dialogs.dart';
import '../theme/app_typography.dart';

import '../l10n/tr.dart';
/// Social-share chooser opened from Balita's Share action — a small sheet
/// of practical destinations rather than jumping straight to the OS share
/// sheet. There's no real share-count endpoint (a citizen's own like and
/// comment are real now, but nothing increments `shares` server-
/// side — confirmed against the backend directly, not assumed), so every
/// destination shares the same plain-text summary [_shareText]; app-
/// specific entries just pre-target that text at each app's own share
/// intent instead of making the citizen pick it out of a full OS chooser.
/// The share action itself is real (it's a genuine OS share/deep-link),
/// only the "N shares" counter it used to bump locally is gone.
///
/// This never crashes when a platform app isn't installed (common on the
/// emulator this is tested on): each app entry tries its own `url_launcher`
/// scheme first and falls back to the native share sheet the moment
/// `canLaunchUrl` says no, rather than assuming the app exists.
class BalitaShareSheet {
  BalitaShareSheet._();

  static Future<void> show(BuildContext context, Announcement post) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _ShareSheet(post: post),
    );
  }
}

/// Every Balita post is the LGU's own (owner, 2026-10-20).
const _who = 'Camalig LGU';

/// The post on the website, as the website's own Share gives it: anyone
/// who opens it lands on that post. Null while there is no residents'
/// website ([webBaseUrl] empty, as in the demo build): the post is shared as
/// text alone.
String? balitaPostLink(Announcement post, {String website = webBaseUrl}) {
  if (website.isEmpty) return null;
  final base = website.endsWith('/') ? website.substring(0, website.length - 1) : website;
  return '$base/citizen/announcements?post=${post.remoteId}';
}

/// Title, then up to 200 characters of the post, then its link (the
/// website shares the same).
String _shareText(Announcement post) {
  final title = post.title?.trim() ?? '';
  var excerpt = post.body.trim();
  // The body carries the title as its first line (Announcement._withTitle).
  if (title.isNotEmpty && excerpt.startsWith(title)) excerpt = excerpt.substring(title.length).trim();
  if (excerpt.length > 200) excerpt = '${excerpt.substring(0, 200).trimRight()}…';
  return [
    if (title.isNotEmpty) title else '$_who — Balita, Camalig',
    if (excerpt.isNotEmpty) excerpt,
    ?balitaPostLink(post),
  ].join('\n\n');
}

class _ShareSheet extends StatelessWidget {
  final Announcement post;
  const _ShareSheet({required this.post});

  Future<void> _launchOrFallback(BuildContext context, Uri uri) async {
    final launched = await canLaunchUrl(uri) && await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (launched) return;
    // App isn't installed (or the platform refused the scheme, common on
    // an emulator) — never a dead tap, always land somewhere useful.
    if (!context.mounted) return;
    await _nativeShare(context);
  }

  Future<void> _nativeShare(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
    await SharePlus.instance.share(
      ShareParams(text: _shareText(post), subject: 'Balita: $_who', sharePositionOrigin: origin),
    );
  }

  Future<void> _copyLink(BuildContext context, String link) async {
    await Clipboard.setData(ClipboardData(text: link));
    if (context.mounted) AppDialogs.toast(context, tr('Link copied'));
  }

  @override
  Widget build(BuildContext context) {
    final text = Uri.encodeComponent(_shareText(post));
    // Facebook shares a link and Copy Link copies one: neither is offered
    // while there is no website to link to.
    final link = balitaPostLink(post);

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(AppSpacing.md),
        padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.md),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(AppRadius.xl)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Share Balita Post', style: TextStyle(fontSize: AppTextSize.card, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: 18,
              runSpacing: 16,
              children: [
                if (link != null)
                  _ShareOption(
                    icon: Icons.facebook_rounded,
                    color: ThirdPartyBrandColors.facebook,
                    label: 'Facebook',
                    onTap: () {
                      Navigator.of(context).pop();
                      _launchOrFallback(
                        context,
                        // Facebook shares a link (`u`); the text alone posts nothing.
                        Uri.parse(
                          'https://www.facebook.com/sharer/sharer.php'
                          '?u=${Uri.encodeComponent(link)}&quote=$text',
                        ),
                      );
                    },
                  ),
                _ShareOption(
                  icon: Icons.chat_bubble_rounded,
                  color: ThirdPartyBrandColors.messenger,
                  label: 'Messenger',
                  onTap: () {
                    Navigator.of(context).pop();
                    _launchOrFallback(context, Uri.parse('fb-messenger://share?text=$text'));
                  },
                ),
                _ShareOption(
                  icon: Icons.alternate_email_rounded,
                  color: Colors.black,
                  label: 'X',
                  onTap: () {
                    Navigator.of(context).pop();
                    _launchOrFallback(context, Uri.parse('https://twitter.com/intent/tweet?text=$text'));
                  },
                ),
                _ShareOption(
                  icon: Icons.forum_rounded,
                  color: ThirdPartyBrandColors.viber,
                  label: 'Viber',
                  onTap: () {
                    Navigator.of(context).pop();
                    _launchOrFallback(context, Uri.parse('viber://forward?text=$text'));
                  },
                ),
                _ShareOption(
                  icon: Icons.chat_rounded,
                  color: ThirdPartyBrandColors.whatsapp,
                  label: 'WhatsApp',
                  onTap: () {
                    Navigator.of(context).pop();
                    _launchOrFallback(context, Uri.parse('whatsapp://send?text=$text'));
                  },
                ),
                if (link != null)
                  _ShareOption(
                    icon: Icons.link_rounded,
                    color: AppColors.slate600,
                    label: 'Copy Link',
                    onTap: () {
                      Navigator.of(context).pop();
                      _copyLink(context, link);
                    },
                  ),
                _ShareOption(
                  icon: Icons.more_horiz_rounded,
                  color: AppColors.slate600,
                  label: 'More',
                  onTap: () {
                    Navigator.of(context).pop();
                    _nativeShare(context);
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }
}

class _ShareOption extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  const _ShareOption({required this.icon, required this.color, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: AppTextSize.fine, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
