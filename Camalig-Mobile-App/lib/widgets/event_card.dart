import '../utils/barangay_name.dart';
import 'package:flutter/material.dart';
import '../utils/app_image.dart';
import 'package:intl/intl.dart';
import '../models/announcement.dart';
import '../screens/events/event_detail_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'camalig_art.dart';

/// One event as its own card, laid out like the PAAIPE Mobile App's events
/// list (Upupapp/PAAIPE-Mobile-APP `EventsView`, `.teresa-event-card`):
/// a 16:9 poster slot, the title with a category chip beside it, then the
/// date/time/place rows. PAAIPE's own sizes and radii are mapped onto the
/// nearest Camalig tokens, and its colours onto Camalig's palette (the
/// only colours this app may use, CLAUDE.md).
///
/// Tapping opens [EventDetailScreen], as a PAAIPE card opens its event.
/// [compact] (Home's preview) drops the poster so two events fit the teaser.
class EventCard extends StatelessWidget {
  final EventItem event;
  final bool compact;

  const EventCard({super.key, required this.event, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? AppSpacing.md : 0),
      child: Semantics(
        button: true,
        label: event.title,
        excludeSemantics: false,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.xl),
            onTap: () => EventDetailScreen.open(context, event),
            // The subtle glass layer: a frosted pane over the quiet page,
            // still opaque enough that the details read at a glance.
            child: GlassSurface.glass(
              radius: AppRadius.xl,
              padding: const EdgeInsets.all(AppSpacing.md),
              // Home's preview leads with the day and month (2026-12
              // refresh), so upcoming dates read at a glance.
              child: compact && event.startsAt != null
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        EventDateBlock(at: event.startsAt!),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(2, 0, 2, AppSpacing.sm),
                                child: EventTitleRow(event: event),
                              ),
                              EventMeta(event: event),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The full card (2026-12-02 redesign): the day and month
                  // and the category ride on the poster, so the title below
                  // has the whole width.
                  if (!compact)
                    Stack(
                      children: [
                        EventPoster(event: event),
                        if (event.startsAt != null)
                          Positioned(left: AppSpacing.md, top: AppSpacing.md, child: EventDateBlock(at: event.startsAt!, onPoster: true)),
                        if (event.category != null)
                          Positioned(
                            right: AppSpacing.md,
                            top: AppSpacing.md,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 160),
                              child: _PosterChip(event.category!),
                            ),
                          ),
                      ],
                    ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(2, compact ? 0 : AppSpacing.md, 2, AppSpacing.sm),
                    child: compact
                        ? EventTitleRow(event: event)
                        : Text(
                            event.title,
                            style: const TextStyle(fontSize: AppTextSize.card, fontWeight: FontWeight.w600, height: 1.4, color: AppColors.textPrimary),
                          ),
                  ),
                  EventMeta(event: event),
                  if (event.description != null && !compact)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, AppSpacing.sm, 2, 0),
                      child: EventDescription(event: event, maxLines: 3),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The day and month on a gold-tinted tile, at the head of Home's compact
/// event card.
class EventDateBlock extends StatelessWidget {
  const EventDateBlock({super.key, required this.at, this.onPoster = false});

  final DateTime at;

  /// White and lifted, over an event's poster.
  final bool onPoster;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      padding: EdgeInsets.symmetric(vertical: onPoster ? AppSpacing.xs + 2 : AppSpacing.sm),
      decoration: BoxDecoration(
        color: onPoster ? AppColors.surface.withValues(alpha: 0.95) : AppColors.gold50,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: onPoster ? null : Border.all(color: AppColors.gold100),
        boxShadow: onPoster
            ? [BoxShadow(color: AppColors.navy900.withValues(alpha: 0.3), blurRadius: 14, offset: const Offset(0, 6), spreadRadius: -4)]
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              DateFormat('MMM').format(at).toUpperCase(),
              style: const TextStyle(fontSize: AppTextSize.fine, fontWeight: FontWeight.w700, color: AppColors.gold700, letterSpacing: 0.4),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              DateFormat('dd').format(at),
              style: const TextStyle(fontSize: AppTextSize.section, fontWeight: FontWeight.w700, color: AppColors.textPrimary, height: 1.15),
            ),
          ),
        ],
      ),
    );
  }
}

/// The description under the rows (PAAIPE `.teresa-event-card > p`): muted,
/// 13pt, a short preview on the card and in full on the event's page.
class EventDescription extends StatelessWidget {
  const EventDescription({super.key, required this.event, this.maxLines});

  final EventItem event;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    return Text(
      event.description ?? '',
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: const TextStyle(fontSize: AppTextSize.helper, height: 1.5, color: AppColors.textMuted),
    );
  }
}

/// The 16:9 poster slot (PAAIPE `.event-poster`): the event's own artwork
/// when it has one, otherwise a soft blue panel with a calendar and who is
/// putting it on. A real event's artwork is its first photo from the Web
/// Admin (2026-10-21); one without photos shows the panel.
class EventPoster extends StatelessWidget {
  const EventPoster({super.key, required this.event, this.radius = AppRadius.lg});

  final EventItem event;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: event.imagePath != null
            ? Image.asset(event.imagePath!, fit: BoxFit.cover)
            : event.imageUrl != null
            ? appImage(
                event.imageUrl!,
                fit: BoxFit.cover,
                semanticLabel: 'Poster for ${event.title}',
                errorBuilder: (_, _, _) => _EventPanel(event: event),
              )
            : _EventPanel(event: event),
      ),
    );
  }
}

/// The plain panel of an event without a poster (or whose poster did not
/// load).
class _EventPanel extends StatelessWidget {
  const _EventPanel({required this.event});

  final EventItem event;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.brand100, AppColors.cyan50],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.calendar_month_outlined, size: 32, color: AppColors.brand600),
          const SizedBox(height: AppSpacing.sm),
          Text(
            event.barangay != null ? brgyLabel(event.barangay!) : 'Municipality of Camalig',
            style: const TextStyle(fontSize: AppTextSize.body, color: AppColors.brand600),
          ),
        ],
      ),
    );
  }
}

/// Title with the category chip beside it (PAAIPE `.event-title-row` and
/// `.soft-chip`; the chip is capped at 40% of the row so a long category
/// never squeezes the title out).
class EventTitleRow extends StatelessWidget {
  const EventTitleRow({super.key, required this.event});

  final EventItem event;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              event.title,
              style: const TextStyle(
                fontSize: AppTextSize.card,
                fontWeight: FontWeight.w500,
                height: 1.4,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          if (event.category != null) ...[
            const SizedBox(width: AppSpacing.sm),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                decoration: BoxDecoration(
                  color: AppColors.brand50,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
                child: Text(
                  event.category!,
                  style: const TextStyle(
                    fontSize: AppTextSize.fine,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    color: AppColors.brand500,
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

/// The icon rows under the title (PAAIPE `.event-meta`): only what the event
/// actually has. Time and venue are optional in the Web Admin, and an empty
/// one used to leave a bare icon with nothing beside it.
class EventMeta extends StatelessWidget {
  const EventMeta({super.key, required this.event});

  final EventItem event;

  @override
  Widget build(BuildContext context) {
    final rows = <(IconData, String)>[
      (Icons.calendar_today_outlined, event.date.isEmpty ? 'Date to be announced' : event.date),
      if (event.recurrence != null) (Icons.repeat_rounded, event.recurrence!),
      if (event.time.trim().isNotEmpty) (Icons.schedule_rounded, event.time.trim()),
      if (_place(event).isNotEmpty) (Icons.place_outlined, _place(event)),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(rows[i].$1, size: 14, color: AppColors.textMuted),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    rows[i].$2,
                    style: const TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// "Bariw Plaza · Brgy. Bariw": the venue, and the barangay when the event is
/// for one barangay only.
String _place(EventItem event) =>
    [event.venue.trim(), if (event.barangay != null) brgyLabel(event.barangay!)].where((s) => s.isNotEmpty).join(' · ');

/// The category on a poster's corner: white and lifted, so it reads on any
/// photo.
class _PosterChip extends StatelessWidget {
  const _PosterChip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: AppTextSize.fine, fontWeight: FontWeight.w700, letterSpacing: 0.2, color: AppColors.brand600),
      ),
    );
  }
}
