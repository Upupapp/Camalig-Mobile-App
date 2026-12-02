import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../utils/app_image.dart';
import '../models/attachment.dart';
import '../models/master_file_document.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/cross_platform_image.dart';
import '../utils/protected_action.dart';
import '../utils/requirement_document_type.dart';
import '../theme/app_typography.dart';
import 'app_dialogs.dart';
import 'image_viewer_scaffold.dart';
import 'camalig_art.dart';

import '../l10n/tr.dart';
/// One requirement's own upload section — the standard per-requirement
/// attachment architecture shared by every Dokyu and Tulong service (see
/// docs on the "each requirement gets its own uploader" change). Reuses the
/// app's existing camera/gallery/document permission handling
/// (`pickImageProtected`/`pickDocumentProtected` from
/// utils/protected_action.dart) rather than a new implementation, and never
/// touches the resident's Master File itself — the parent screen owns that
/// (via [onAttachNew]/[onUseExisting]) so this widget stays a pure,
/// stateless presentation of "this one requirement's current attachment".
class RequirementUploader extends StatelessWidget {
  final RequirementInfo requirement;
  final Attachment? attachment;

  /// The calling module's own identity color (Camalig blue for Dokyu,
  /// green for Tulong) — used for the upload prompt and the "Replace"
  /// action, so both modules share this widget's structure/behavior
  /// without becoming visually identical. Status colors (emerald for an
  /// existing-document offer, rose for Remove) stay fixed regardless of
  /// module, since those represent outcome, not brand identity.
  final Color accent;

  /// The resident's existing Master File document for this requirement's
  /// document type, if any — null when there's nothing to offer for reuse.
  /// Ignored once [attachment] is set (the attached state always takes
  /// priority over the reuse offer).
  final MasterFileDocument? existingMasterDoc;

  /// A brand-new file was picked (camera/gallery/document) — the parent is
  /// responsible for both attaching it locally and saving it to the Master
  /// File (see MasterFileService.saveOrUpdate).
  final ValueChanged<Attachment> onAttachNew;

  /// The resident chose to reuse [existingMasterDoc] — the parent copies
  /// its `attachment` onto this requirement locally; the Master File itself
  /// is never re-written for a reuse.
  final VoidCallback onUseExisting;

  /// Null hides Remove: a document already on the server (the request detail
  /// screen) can only be replaced, and a Remove that did nothing was shown.
  final VoidCallback? onRemove;

  /// False where the requirement's name is already printed just above (the
  /// request detail's lists), so it is not shown twice.
  final bool showTitle;

  /// Documents in the resident's Papeles on the server that may be attached
  /// here by reference, whatever their type: the web portal's "Or reuse from
  /// Papeles". Empty (with [onUsePapeles] null) where only a new file is
  /// taken, e.g. a replacement.
  final List<MasterFileDocument> papelesChoices;
  final ValueChanged<MasterFileDocument>? onUsePapeles;

  const RequirementUploader({
    super.key,
    required this.requirement,
    required this.attachment,
    required this.accent,
    required this.existingMasterDoc,
    required this.onAttachNew,
    required this.onUseExisting,
    this.onRemove,
    this.showTitle = true,
    this.papelesChoices = const [],
    this.onUsePapeles,
  });

  Future<void> _pickNew(BuildContext context) async {
    final source = await showModalBottomSheet<_UploadSource>(
      context: context,
      // Scrolls rather than overflowing: with "From My Papeles" it is five
      // rows, more than a short screen or a large text size fits.
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _UploadSourceSheet(
        requirementLabel: requirement.label,
        offerPapeles: papelesChoices.isNotEmpty && onUsePapeles != null,
      ),
    );
    if (source == null || !context.mounted) return;

    switch (source) {
      case _UploadSource.papeles:
        final doc = await showModalBottomSheet<MasterFileDocument>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (ctx) => _PapelesPickerSheet(documents: papelesChoices),
        );
        if (doc != null) onUsePapeles?.call(doc);
      case _UploadSource.camera:
      case _UploadSource.gallery:
        final file = await pickImageProtected(
          context,
          source: source == _UploadSource.camera ? ImageSource.camera : ImageSource.gallery,
          // A phone's full-size photo at quality 85 often passes the
          // server's 5 MB; 2000 px still reads every line of a document.
          maxDimension: 2000,
        );
        if (file == null || !context.mounted) return;
        final bytes = await file.readAsBytes();
        if (!context.mounted) return;
        if (_refuseOversize(context, file.name, bytes.length)) return;
        onAttachNew(
          Attachment(
            id: 'att-${DateTime.now().microsecondsSinceEpoch}',
            fileName: file.name,
            category: AttachmentCategoryX.fromExtension(file.name.split('.').last),
            sizeBytes: bytes.length,
            localPath: file.path,
            bytes: bytes,
            addedAt: DateTime.now(),
            documentTypeLabel: requirement.label,
          ),
        );
      case _UploadSource.document:
        // What the server accepts (config camalig.uploads.allowed_mime):
        // a Word file was offered here and then refused on upload.
        final result = await pickDocumentProtected(context, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp']);
        if (result == null || result.files.isEmpty) return;
        // One file per requirement: a picker that returns more keeps the
        // first rather than throwing.
        final f = result.files.first;
        if (f.bytes == null) return;
        if (!context.mounted) return;
        if (_refuseOversize(context, f.name, f.bytes!.length)) return;
        onAttachNew(
          Attachment(
            id: 'att-${DateTime.now().microsecondsSinceEpoch}',
            fileName: f.name,
            category: AttachmentCategoryX.fromExtension(f.extension ?? ''),
            sizeBytes: f.size,
            localPath: f.path,
            bytes: f.bytes,
            addedAt: DateTime.now(),
            documentTypeLabel: requirement.label,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showTitle)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  requirement.label,
                  style: const TextStyle(fontSize: AppTextSize.helper, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
              ),
              if (!requirement.isRequired)
                Container(
                  margin: const EdgeInsets.only(left: AppSpacing.xs),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: AppSpacing.xs),
                  decoration: BoxDecoration(color: AppColors.slate100, borderRadius: BorderRadius.circular(AppRadius.full)),
                  child: Text(
                    tr('Optional'),
                    style: const TextStyle(fontSize: AppTextSize.fine, fontWeight: FontWeight.w700, color: AppColors.slate500),
                  ),
                ),
            ],
          ),
          if (showTitle) const SizedBox(height: AppSpacing.sm),
          if (!requirement.requiresUpload)
            const _StaffProcessNote()
          else if (attachment != null)
            _AttachedTile(
              attachment: attachment!,
              accent: accent,
              onView: () => _openViewer(context),
              onReplace: () => _pickNew(context),
              onRemove: onRemove,
            )
          else if (existingMasterDoc != null)
            _ExistingDocumentPrompt(
              masterDoc: existingMasterDoc!,
              onUseExisting: onUseExisting,
              onUploadNew: () => _pickNew(context),
            )
          else
            _UploadPrompt(label: requirement.label, accent: accent, onTap: () => _pickNew(context)),
        ],
      ),
    );
  }

  /// Says why a file is not attached when the server would refuse it for
  /// its size, so the resident is not refused only at Submit. True when
  /// refused.
  static bool _refuseOversize(BuildContext context, String fileName, int bytes) {
    final reason = requirementFileTooLarge(fileName, bytes);
    if (reason == null) return false;
    AppDialogs.toast(context, reason, success: false);
    return true;
  }

  void _openViewer(BuildContext context) {
    final a = attachment!;
    if (a.category != AttachmentCategory.image) return;
    // A Papeles document attached by reference may have no copy here.
    if (attachmentImage(a) == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _AttachmentImageViewer(title: requirement.label, attachment: a),
      ),
    );
  }
}

/// The server's size limits for a requirement file (the backend
/// config camalig.uploads.max_image_bytes / max_document_bytes).
const maxRequirementImageBytes = 5 * 1024 * 1024;
const maxRequirementDocumentBytes = 10 * 1024 * 1024;

/// Why the server would refuse a requirement file of [bytes] for its size
/// (UploadService: an image up to 5 MB, a PDF up to 10 MB), or null when it
/// fits. A photo was sent at full size and refused only after Submit.
String? requirementFileTooLarge(String fileName, int bytes) {
  final isImage = AttachmentCategoryX.fromExtension(fileName.split('.').last) == AttachmentCategory.image;
  if (bytes <= (isImage ? maxRequirementImageBytes : maxRequirementDocumentBytes)) return null;
  return isImage
      ? tr('That photo is larger than 5 MB. Please take or choose a smaller one.')
      : tr('That file is larger than 10 MB. Please choose a smaller one.');
}

/// What a requirement's image attachment can be shown from: the copy on
/// this phone, else the server's own (a requirement already filed carries
/// only its signed URL). Null when neither is here - a Papeles document
/// attached by reference - and then View is not offered: it did nothing.
ImageProvider? attachmentImage(Attachment a) {
  final local = pickedFileImageProvider(bytes: a.bytes, path: a.localPath);
  if (local != null) return local;
  final url = a.remoteUrl;
  return url == null || url.isEmpty ? null : appImageProvider(url);
}

enum _UploadSource { camera, gallery, document, papeles }

class _UploadSourceSheet extends StatelessWidget {
  final String requirementLabel;
  final bool offerPapeles;
  const _UploadSourceSheet({required this.requirementLabel, this.offerPapeles = false});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(AppSpacing.md),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.sm),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      requirementLabel,
                      style: const TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    ),
                  ),
                ),
                _option(context, Icons.photo_camera_outlined, tr('Take Photo'), _UploadSource.camera),
                _option(context, Icons.image_outlined, tr('Choose Image'), _UploadSource.gallery),
                _option(context, Icons.description_outlined, tr('Choose File / PDF'), _UploadSource.document),
                if (offerPapeles) _option(context, Icons.folder_copy_outlined, tr('From My Papeles'), _UploadSource.papeles),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.close_rounded, color: AppColors.rose600),
                  title: Text(tr('Cancel'), style: TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w500, color: AppColors.rose600)),
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _option(BuildContext context, IconData icon, String label, _UploadSource source) {
    return ListTile(
      leading: Icon(icon, color: AppColors.brand600),
      title: Text(label, style: const TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w500)),
      onTap: () => Navigator.pop(context, source),
    );
  }
}

/// The resident's Papeles documents, any one of which can satisfy this
/// requirement: the officer reviewing the request decides whether it does.
class _PapelesPickerSheet extends StatelessWidget {
  final List<MasterFileDocument> documents;
  const _PapelesPickerSheet({required this.documents});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(AppSpacing.md),
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
                child: Text(
                  tr('From My Papeles'),
                  style: const TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final d in documents)
                      ListTile(
                        leading: const Icon(Icons.description_outlined, color: AppColors.brand600),
                        title: Text(d.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          d.attachment.fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted),
                        ),
                        onTap: () => Navigator.pop(context, d),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.close_rounded, color: AppColors.rose600),
                title: Text(tr('Cancel'), style: TextStyle(fontSize: AppTextSize.body, fontWeight: FontWeight.w500, color: AppColors.rose600)),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UploadPrompt extends StatelessWidget {
  final String label;
  final Color accent;
  final VoidCallback onTap;
  const _UploadPrompt({required this.label, required this.accent, required this.onTap});

  @override
  Widget build(BuildContext context) {
    // Its own button node, named for its document (live test 2026-10-07,
    // A11Y-1): inside the correction card it merged into one paragraph with
    // the card's text, so TalkBack had no "Upload ..." button to activate.
    return Semantics(
      container: true,
      button: true,
      label: '${tr('Upload')} $label',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg, horizontal: AppSpacing.sm),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
            color: accent.withValues(alpha: 0.08),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.upload_file_outlined, color: accent, size: 20),
              const SizedBox(height: AppSpacing.xs),
              // Requirement-specific, not a generic "Upload Document" — see
              // this widget's own doc comment. No maxLines/overflow set, so a
              // long requirement name wraps onto a second line instead of
              // being truncated or overflowing.
              Text(
                '${tr('Upload')} $label',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: AppTextSize.helper, fontWeight: FontWeight.w600, color: accent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Existing document found" — offers the resident's Master File match for
/// this requirement's document type instead of forcing another upload (see
/// this project's own document-reuse rule). Never guesses on its own
/// whether the match is still appropriate (no expiry/validity tracking
/// exists yet to check) — always leaves the choice to the resident.
class _ExistingDocumentPrompt extends StatelessWidget {
  final MasterFileDocument masterDoc;
  final VoidCallback onUseExisting;
  final VoidCallback onUploadNew;

  const _ExistingDocumentPrompt({required this.masterDoc, required this.onUseExisting, required this.onUploadNew});

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      radius: AppRadius.xl,
      padding: const EdgeInsets.all(AppSpacing.md),
      tint: AppColors.emerald50,
      tintEnd: AppColors.emerald50,
      rim: AppColors.emerald500,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.folder_copy_outlined, size: 15, color: AppColors.emerald700),
              const SizedBox(width: AppSpacing.xs),
              // Flexible — this card's available width was previously only
              // ever exercised inside NewRequestScreen (Dokyu); reusing the
              // same per-requirement uploaders inside
              // ServiceRequestWizardScreen's own (slightly narrower) page
              // padding overflowed this unwrapped Text on the right.
              Flexible(
                child: Text(
                  tr('Existing document found'),
                  style: const TextStyle(fontSize: AppTextSize.label, fontWeight: FontWeight.w700, color: AppColors.emerald700),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            masterDoc.attachment.fileName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: AppTextSize.helper, fontWeight: FontWeight.w600, color: AppColors.slate700),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onUploadNew,
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm)),
                  child: Text(tr('Upload New Document'), style: const TextStyle(fontSize: AppTextSize.label)),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: ElevatedButton(
                  onPressed: onUseExisting,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.emerald500,
                    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  ),
                  child: Text(tr('Use Existing Document'), style: const TextStyle(fontSize: AppTextSize.label, color: Colors.white)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The compact attached state — thumbnail/icon, filename, category + size,
/// then View (image attachments only — this demo has no PDF/DOCX renderer)
/// / Replace / Remove.
class _AttachedTile extends StatelessWidget {
  final Attachment attachment;
  final Color accent;
  final VoidCallback onView;
  final VoidCallback onReplace;
  final VoidCallback? onRemove;

  const _AttachedTile({
    required this.attachment,
    required this.accent,
    required this.onView,
    required this.onReplace,
    this.onRemove,
  });

  ({Color bg, Color fg, IconData icon}) get _style => switch (attachment.category) {
    AttachmentCategory.image => (bg: AppColors.brand50, fg: AppColors.brand500, icon: Icons.image_outlined),
    AttachmentCategory.pdf => (bg: AppColors.rose50, fg: AppColors.rose600, icon: Icons.picture_as_pdf_outlined),
    AttachmentCategory.docx => (bg: AppColors.blue50, fg: AppColors.blue700, icon: Icons.description_outlined),
    AttachmentCategory.video => (bg: AppColors.rose50, fg: AppColors.rose600, icon: Icons.videocam_outlined),
    AttachmentCategory.other => (bg: AppColors.slate100, fg: AppColors.slate500, icon: Icons.insert_drive_file_outlined),
  };

  @override
  Widget build(BuildContext context) {
    final s = _style;
    final isImage = attachment.category == AttachmentCategory.image;
    final provider = isImage ? pickedFileImageProvider(bytes: attachment.bytes, path: attachment.localPath) : null;
    // View opens the copy here or the server's; with neither (a Papeles
    // document attached by reference) it is not offered, where it did nothing.
    final viewable = isImage && attachmentImage(attachment) != null;

    return GlassSurface(
      radius: AppRadius.xl,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: provider != null
                    ? Image(image: provider, width: 44, height: 44, fit: BoxFit.cover)
                    : Container(width: 44, height: 44, color: s.bg, child: Icon(s.icon, size: 19, color: s.fg)),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      attachment.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: AppTextSize.helper, fontWeight: FontWeight.w600, color: AppColors.slate700),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${attachment.category.shortLabel} • ${attachment.readableSize} • ${tr('Uploaded')}',
                      style: const TextStyle(fontSize: AppTextSize.fine, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              if (viewable) _actionButton(tr('View'), onView, color: accent),
              if (viewable) const SizedBox(width: AppSpacing.md),
              _actionButton(tr('Replace'), onReplace, color: accent),
              if (onRemove != null) ...[
                const SizedBox(width: AppSpacing.md),
                _actionButton(tr('Remove'), onRemove!, color: AppColors.rose600),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionButton(String label, VoidCallback onTap, {required Color color}) {
    // Its own button for a screen reader. Inside the correction card the tap
    // merged into the whole card, so TalkBack could not reach "Replace" on
    // its own (re-test of the QA fixes, 2026-10-04).
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs, horizontal: AppSpacing.xs),
          child: Text(label, style: TextStyle(fontSize: AppTextSize.label, fontWeight: FontWeight.w600, color: color)),
        ),
      ),
    );
  }
}

/// Shown instead of an upload control for a requirement that isn't
/// something the resident attaches a file for — see RequirementInfo
/// .requiresUpload's own doc comment for the two cases this covers
/// (an internal staff/office process, or descriptive record-identifying
/// text already captured elsewhere). Still names the requirement in its
/// own card above this note (never hidden), just never offers a button
/// that would ask the resident to upload something nobody expects them to.
class _StaffProcessNote extends StatelessWidget {
  const _StaffProcessNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.slate400),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              tr('Handled by our staff during processing — no document to upload here.'),
              style: const TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttachmentImageViewer extends StatelessWidget {
  final String title;
  final Attachment attachment;
  const _AttachmentImageViewer({required this.title, required this.attachment});

  @override
  Widget build(BuildContext context) => ImageViewerScaffold(
    title: title,
    image: attachmentImage(attachment),
    semanticLabel: title,
  );
}
