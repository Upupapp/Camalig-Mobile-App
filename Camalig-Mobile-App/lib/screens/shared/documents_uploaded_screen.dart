import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../widgets/status_chip.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/attachment.dart';
import '../../models/master_file_document.dart';
import '../../models/uploaded_document.dart';
import '../../services/citizen_session_service.dart';
import '../../services/master_file_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/app_image.dart';
import '../../utils/cross_platform_image.dart';
import '../../utils/protected_action.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/camalig_art.dart';
import '../../widgets/subpage_chrome.dart';
import '../../theme/app_typography.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../services/api_client.dart';
import '../../services/json_read.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/image_viewer_scaffold.dart';
import 'pdf_viewer_screen.dart';

import '../../l10n/tr.dart';
/// Resident-facing history/library of every document uploaded through a
/// Dokyu or Tulong requirement uploader (see widgets/requirement_uploader.dart)
/// — read-only, no delete.
///
/// Since 2026-10-04 the list is the server's (GET /citizen/uploads): every
/// file attached to the resident's requests, from this phone or the website,
/// each once, with replaced files marked. The phone's own records listed one
/// replacement twice and nothing attached on the website. They remain the
/// fallback when the server cannot be reached. Synced with the resident's Papeles wallet on the
/// server (MasterFileService.syncFromServer). Distinct from the Master File (see
/// MasterFileDocument's own doc comment): the Master File is the reusable
/// "offer this again" canonical copy per document type, one entry per type;
/// this screen instead lists every document a resident has ever uploaded
/// through the app, exactly as it happened, and reads from the very same
/// MasterFileService store without duplicating or reinterpreting its data —
/// no second storage system, per this feature's own scope.
class DocumentsUploadedScreen extends StatefulWidget {
  const DocumentsUploadedScreen({super.key});

  @override
  State<DocumentsUploadedScreen> createState() => _DocumentsUploadedScreenState();
}

class _DocumentsUploadedScreenState extends State<DocumentsUploadedScreen> {
  int _tab = 0; // 0 = All, 1 = Dokyu, 2 = Tulong, 3 = Papeles
  bool _adding = false;

  /// The website's file-type filter on Papeles: null = every type.
  AttachmentCategory? _type;

  /// Adds a file to the Papeles wallet, outside any request (parity with the
  /// website's My Documents, 2026-10-15).
  Future<void> _add() async {
    final accountId = context.read<CitizenSessionService>().account?.id;
    if (accountId == null || _adding) return;
    final picked = await pickDocumentProtected(
      context,
      // What the server accepts (config camalig.uploads.allowed_mime).
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
      withData: false,
      explanation: 'Camalig needs access to your files so you can keep a document in your Papeles.',
    );
    final file = picked?.files.singleOrNull;
    if (file == null || file.path == null || !mounted) return;
    final dot = file.name.lastIndexOf('.');
    final name = await _askName(dot > 0 ? file.name.substring(0, dot) : file.name);
    if (name == null || !mounted) return;
    setState(() => _adding = true);
    try {
      await context.read<MasterFileService>().addToWallet(accountId: accountId, name: name, filePath: file.path!);
      if (mounted) AppDialogs.toast(context, 'Added to your Papeles.');
    } on ApiException catch (e) {
      if (mounted) AppDialogs.toast(context, e.message(), success: false);
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<String?> _askName(String initial) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Name this document'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 120,
          decoration: const InputDecoration(hintText: 'e.g. Barangay clearance 2026'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(tr('Cancel'))),
          FilledButton(
            onPressed: () {
              final v = controller.text.trim();
              if (v.isNotEmpty) Navigator.of(context).pop(v);
            },
            child: Text(tr('Add')),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  /// Null until the server answers; then the list this screen shows.
  List<UploadedDocument>? _uploads;
  bool _uploadsFailed = false;

  /// When [_uploads] was read. Its links are signed for five minutes
  /// (UploadService::temporaryUrl), so an older list is read again before a
  /// file opens.
  DateTime? _uploadsAt;
  static const _linkLifetime = Duration(minutes: 4);

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh({bool report = false}) => Future.wait([_loadUploads(report: report), _sync(report: report)]);

  /// Whether the list was read.
  Future<bool> _loadUploads({bool report = false}) async {
    try {
      final res = await api.get('/citizen/uploads');
      final rows = JsonRead.rows(res.list, UploadedDocument.fromJson);
      if (!mounted) return false;
      setState(() {
        _uploads = rows;
        _uploadsFailed = false;
        _uploadsAt = DateTime.now();
      });
      return true;
    } on ApiException catch (e) {
      if (!mounted) return false;
      setState(() => _uploadsFailed = true);
      if (report) AppDialogs.toast(context, e.message(), success: false);
      return false;
    }
  }

  /// [document] as the server has it now, its link good to open: the list is
  /// read again when it is older than its links, or when the file was still
  /// being checked (QA 2026-11-18: a tap after five minutes showed "Preview
  /// not available", and "Try again in a minute" never came true). Null when
  /// it could not be read again (the reason was shown).
  Future<UploadedDocument?> _current(UploadedDocument document) async {
    final at = _uploadsAt;
    final fresh = at != null && DateTime.now().difference(at) < _linkLifetime;
    if (fresh && document.url != null) return document;
    if (!await _loadUploads(report: true)) return null;
    for (final d in _uploads ?? const <UploadedDocument>[]) {
      if (d.ref == document.ref &&
          d.requirement == document.requirement &&
          d.fileName == document.fileName &&
          d.uploadedAt == document.uploadedAt) {
        return d;
      }
    }
    return document;
  }

  /// Pulls the resident's Papeles wallet from the server (GET
  /// /citizen/papeles). Offline, the list on this device still shows.
  Future<void> _sync({bool report = false}) async {
    final accountId = context.read<CitizenSessionService>().account?.id;
    if (accountId == null) return;
    try {
      await context.read<MasterFileService>().syncFromServer(accountId);
    } on ApiException catch (e) {
      if (report && mounted) AppDialogs.toast(context, e.message(), success: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountId = context.watch<CitizenSessionService>().account?.id;
    final documents = accountId == null
        ? const <MasterFileDocument>[]
        : context.watch<MasterFileService>().documentsFor(accountId);

    final filtered = switch (_tab) {
      1 => documents.where((d) => d.origin == 'Dokyu').toList(),
      2 => documents.where((d) => d.origin == 'Tulong').toList(),
      3 => documents.where((d) => _type == null || d.attachment.category == _type).toList(),
      // documentsFor() returns an unmodifiable list — .toList() here makes
      // a fresh, sortable copy, same as the two branches above already do.
      _ => documents.toList(),
    }..sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));

    // The server's list, newest first, when it has answered.
    final uploads = _uploads;
    final serverRows = uploads == null || _tab == 3
        ? null
        : switch (_tab) {
            1 => uploads.where((d) => d.isDokyu).toList(),
            2 => uploads.where((d) => !d.isDokyu).toList(),
            _ => uploads,
          };
    final isEmpty = serverRows == null ? filtered.isEmpty : serverRows.isEmpty;
    // Not "No documents uploaded yet" before the server has answered.
    final loading = isEmpty && _tab != 3 && uploads == null && !_uploadsFailed;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CamaligAppBar(
        title: tr('Documents Uploaded'),
        subtitle: _tab == 3
            ? 'Your Papeles: documents kept on your account, ready to attach to any request.'
            : 'Documents you’ve uploaded through Dokyu and Tulong requests.',
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _UnderlineTabs(
                labels: [tr('All'), 'Dokyu', 'Tulong', 'Papeles'],
                selectedIndex: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              if (_tab == 3) ...[
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final (label, type) in [
                      ('All types', null),
                      ('Images', AttachmentCategory.image),
                      ('PDF', AttachmentCategory.pdf),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: _type == type,
                        showCheckmark: false,
                        shape: const StadiumBorder(),
                        backgroundColor: AppColors.surface,
                        selectedColor: AppColors.navy900,
                        side: BorderSide(color: _type == type ? AppColors.navy900 : AppColors.slate200),
                        labelStyle: AppTypography.labelText.copyWith(
                          fontWeight: FontWeight.w600,
                          color: _type == type ? AppColors.surface : AppColors.slate700,
                        ),
                        onSelected: (_) => setState(() => _type = type),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _AddDocumentButton(loading: _adding, onPressed: _adding ? null : _add),
              ] else if (serverRows == null && _uploadsFailed) ...[
                const SizedBox(height: AppSpacing.md),
                const Text(
                  'Showing the documents saved on this phone. Pull down to load everything you uploaded, from the '
                  'app or the website.',
                  style: TextStyle(fontSize: AppTextSize.label, color: AppColors.textMuted, height: 1.4),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => _refresh(report: true),
                  child: isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            loading
                                ? const Padding(
                                    padding: EdgeInsets.all(AppSpacing.xxxl),
                                    child: Center(child: CamaligLoader()),
                                  )
                                : _tab == 3
                                ? const EmptyState(
                                    icon: Icons.folder_open_outlined,
                                    title: 'No documents in your Papeles yet',
                                    description:
                                        'Add an ID, a certificate or any document to keep it here and attach it to '
                                        'a request later.',
                                  )
                                : EmptyState(
                                    icon: Icons.folder_open_outlined,
                                    title: tr('No documents uploaded yet'),
                                    description:
                                        'Documents you upload while submitting a Dokyu or Tulong request will '
                                        'appear here.',
                                  ),
                          ],
                        )
                      // Every row in one white card, hairlines between them.
                      : ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
                          children: [
                            MenuGroupCard(
                              children: serverRows != null
                                  ? [for (final d in serverRows) _UploadCard(document: d, current: _current)]
                                  : [for (final d in filtered) _DocumentCard(key: ValueKey(d.id), document: d)],
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

({Color bg, Color fg, IconData icon}) _styleFor(AttachmentCategory category) => switch (category) {
    AttachmentCategory.image => (bg: AppColors.brand50, fg: AppColors.brand500, icon: Icons.image_outlined),
    AttachmentCategory.pdf => (bg: AppColors.rose50, fg: AppColors.rose600, icon: Icons.picture_as_pdf_outlined),
    AttachmentCategory.docx => (bg: AppColors.blue50, fg: AppColors.blue700, icon: Icons.description_outlined),
    AttachmentCategory.video => (bg: AppColors.rose50, fg: AppColors.rose600, icon: Icons.videocam_outlined),
    AttachmentCategory.other => (
      bg: AppColors.slate100,
      fg: AppColors.slate500,
      icon: Icons.insert_drive_file_outlined,
    ),
  };

/// A small pill: Dokyu in sage, Tulong in gold, anything else in slate.
Widget _tag(String label, {Color background = AppColors.slate100, Color foreground = AppColors.slate700}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(AppRadius.full)),
    child: Text(label, style: AppTypography.fine.copyWith(fontWeight: FontWeight.w700, color: foreground)),
  );
}

/// The module's own pill colours.
Widget _moduleTag(String label, {required bool dokyu}) => dokyu
    ? _tag(label, background: AppColors.brand50, foreground: AppColors.brand700)
    : _tag(label, background: AppColors.gold50, foreground: AppColors.gold700);

/// The file's kind as a small page: its icon over its short label (PDF, IMG).
class _FileThumb extends StatelessWidget {
  const _FileThumb({required this.category, this.child});

  final AttachmentCategory category;

  /// A picture's own thumbnail in place of the icon, where there is one.
  final Widget? child;

  static const double width = 44;
  static const double height = 52;

  @override
  Widget build(BuildContext context) {
    final s = _styleFor(category);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: width,
        height: height,
        alignment: Alignment.center,
        color: s.bg,
        child: child ??
            ExcludeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(s.icon, size: 18, color: s.fg),
                  const SizedBox(height: 2),
                  Text(category.shortLabel, style: AppTypography.fine.copyWith(fontWeight: FontWeight.w700, color: s.fg)),
                ],
              ),
            ),
      ),
    );
  }
}

/// Text tabs underlined in gold (the redesign's tab style).
class _UnderlineTabs extends StatelessWidget {
  const _UnderlineTabs({required this.labels, required this.selectedIndex, required this.onChanged});

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.slate200))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpacing.xl),
              Semantics(
                selected: i == selectedIndex,
                child: InkWell(
                  onTap: () => onChanged(i),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: AppSizes.minTouchTarget),
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: i == selectedIndex ? AppColors.gold500 : AppColors.clear, width: 3),
                      ),
                    ),
                    child: Text(
                      labels[i],
                      style: AppTypography.bodyText.copyWith(
                        fontWeight: i == selectedIndex ? FontWeight.w700 : FontWeight.w600,
                        color: i == selectedIndex ? AppColors.navy900 : AppColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Add a document": a dashed sage button.
class _AddDocumentButton extends StatelessWidget {
  const _AddDocumentButton({required this.loading, required this.onPressed});

  final bool loading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: Material(
        color: AppColors.brand50,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: onPressed,
          child: CustomPaint(
            painter: const _DashedBorderPainter(color: AppColors.brand300, radius: AppRadius.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSizes.buttonHeightLg),
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (loading)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.brand700),
                      )
                    else
                      const Icon(Icons.add_rounded, size: 20, color: AppColors.brand700),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'Add a document',
                      style: AppTypography.bodyText.copyWith(fontWeight: FontWeight.w700, color: AppColors.brand700),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).deflate(1));
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter old) => old.color != color || old.radius != radius;
}

/// Whether a file of [category] opens inside the app rather than in another.
bool _opensInApp(AttachmentCategory category) =>
    category == AttachmentCategory.image || (category == AttachmentCategory.pdf && PdfViewerScreen.supported);

/// One file from the server's list. Opens through its signed link; a file
/// the scan has not cleared says why it cannot be opened.
class _UploadCard extends StatelessWidget {
  final UploadedDocument document;

  /// The file as the server has it now, with a link that still opens.
  final Future<UploadedDocument?> Function(UploadedDocument document) current;
  const _UploadCard({required this.document, required this.current});

  Future<void> _open(BuildContext context) async {
    final document = await current(this.document);
    if (document == null || !context.mounted) return;
    final reason = document.unavailableReason;
    if (reason != null) {
      AppDialogs.toast(context, reason, success: false);
      return;
    }
    final uri = Uri.tryParse(document.url!);
    // Inside the app (owner, 2026-11-06): a picture in the zoom viewer, a
    // PDF in the PDF viewer. Anything else still goes to another app.
    final category = AttachmentCategoryX.fromExtension(document.extension);
    if (uri != null && category == AttachmentCategory.image) {
      Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => _DocumentViewer(title: document.requirement, provider: appImageProvider(uri.toString())),
        ),
      );
      return;
    }
    if (uri != null && category == AttachmentCategory.pdf && PdfViewerScreen.supported) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PdfViewerScreen(
            title: document.requirement,
            fileName: document.fileName,
            load: () => PdfViewerScreen.fetch(uri),
          ),
        ),
      );
      return;
    }
    if (uri == null || !await launchUrl(launchableUri(uri), mode: LaunchMode.externalApplication)) {
      if (context.mounted) AppDialogs.toast(context, 'This document could not be opened.', success: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final category = AttachmentCategoryX.fromExtension(document.extension);
    final when = document.uploadedAt;
    return InkWell(
      onTap: () => _open(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(
          children: [
            _FileThumb(category: category),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    document.requirement,
                    style: AppTypography.bodyText.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    document.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelText.copyWith(fontWeight: FontWeight.w400, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _moduleTag(document.isDokyu ? 'Dokyu' : 'Tulong', dokyu: document.isDokyu),
                      if (document.service != null) _tag(document.service!),
                      _tag(document.ref),
                      if (!document.current) _tag(tr('Replaced'), foreground: AppColors.slate600),
                      Text(
                        when == null
                            ? category.shortLabel
                            : '${category.shortLabel} · ${DateFormat('MMM d, y').format(when)}',
                        style: AppTypography.fine.copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(
              document.url == null
                  ? Icons.hourglass_empty_rounded
                  : _opensInApp(category)
                  ? Icons.chevron_right_rounded
                  : Icons.open_in_new_rounded,
              size: 18,
              color: AppColors.slate400,
            ),
          ],
        ),
      ),
    );
  }
}

/// A Papeles document, as the website shows it (parity check, 2026-10-26):
/// a picture has its thumbnail and opens in the app to zoom; any file can be
/// downloaded. A server copy is reached through a short-lived signed link.
class _DocumentCard extends StatefulWidget {
  final MasterFileDocument document;
  const _DocumentCard({super.key, required this.document});

  @override
  State<_DocumentCard> createState() => _DocumentCardState();
}

class _DocumentCardState extends State<_DocumentCard> {
  /// Signed links by document, kept a few minutes (they expire).
  static final Map<String, (String, DateTime)> _links = {};

  Future<String?>? _thumb;
  bool _downloading = false;

  MasterFileDocument get document => widget.document;
  bool get _isDokyu => document.origin == 'Dokyu';
  bool get _isRemote => document.id.startsWith('pap-');
  bool get _isImage => document.attachment.category == AttachmentCategory.image;
  bool get _isPdf =>
      document.attachment.category == AttachmentCategory.pdf || PdfViewerScreen.isPdfName(document.attachment.fileName);

  /// The copy on this phone, when there is one with something in it.
  Future<Uint8List?> _localBytes() async {
    final bytes = document.attachment.bytes;
    if (bytes != null && bytes.isNotEmpty) return bytes;
    final local = document.attachment.localPath;
    if (!kIsWeb && local != null && local.isNotEmpty && File(local).existsSync()) {
      final read = await File(local).readAsBytes();
      if (read.isNotEmpty) return read;
    }
    return null;
  }

  bool get _hasLocalCopy {
    final bytes = document.attachment.bytes;
    if (bytes != null && bytes.isNotEmpty) return true;
    final local = document.attachment.localPath;
    return !kIsWeb && local != null && local.isNotEmpty && File(local).existsSync();
  }

  void _openPdf(BuildContext context, Future<Uint8List> Function() load) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PdfViewerScreen(title: document.label, fileName: document.attachment.fileName, load: load),
      ),
    );
  }

  /// A PDF on this phone opens from the phone's copy; one only on the
  /// server, through its signed link.
  void _openLocalPdf(BuildContext context) {
    _openPdf(context, () async {
      final local = await _localBytes();
      if (local != null) return local;
      final url = await _link();
      final uri = url == null ? null : Uri.tryParse(url);
      if (uri == null) throw StateError('No link');
      return PdfViewerScreen.fetch(uri);
    });
  }

  @override
  void initState() {
    super.initState();
    _loadThumb();
  }

  // A list row can be handed another document (a filter changed).
  @override
  void didUpdateWidget(_DocumentCard old) {
    super.didUpdateWidget(old);
    if (old.document.id != document.id) _loadThumb();
  }

  void _loadThumb() {
    final local = pickedFileImageProvider(bytes: document.attachment.bytes, path: document.attachment.localPath);
    _thumb = _isRemote && _isImage && local == null ? _link().catchError((Object _) => null) : null;
  }

  Future<String?> _link() async {
    final cached = _links[document.id];
    if (cached != null && DateTime.now().difference(cached.$2) < const Duration(minutes: 4)) return cached.$1;
    final url = await context.read<MasterFileService>().downloadUrl(document);
    if (url != null) _links[document.id] = (url, DateTime.now());
    return url;
  }

  Future<void> _openRemote(BuildContext context) async {
    try {
      final url = await _link();
      if (!context.mounted) return;
      final uri = url == null ? null : Uri.tryParse(url);
      if (uri != null && _isImage) {
        Navigator.of(context).push(
          MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => _DocumentViewer(title: document.label, provider: appImageProvider(url!)),
          ),
        );
        return;
      }
      if (uri != null && _isPdf && PdfViewerScreen.supported) {
        _openPdf(context, () => PdfViewerScreen.fetch(uri));
        return;
      }
      if (uri == null || !await launchUrl(launchableUri(uri), mode: LaunchMode.externalApplication)) {
        if (context.mounted) AppDialogs.toast(context, 'This document could not be opened.', success: false);
      }
    } on ApiException catch (e) {
      if (context.mounted) AppDialogs.toast(context, e.message(), success: false);
    }
  }

  /// Saves a copy through the phone's share sheet ("Save to device", Drive,
  /// a chat), as the website's Download saves it to the computer.
  Future<void> _download(BuildContext context) async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      List<int>? bytes = document.attachment.bytes;
      final local = document.attachment.localPath;
      if (bytes == null && local != null && local.isNotEmpty && File(local).existsSync()) {
        bytes = await File(local).readAsBytes();
      }
      if (bytes == null) {
        final url = await _link();
        final uri = url == null ? null : Uri.tryParse(url);
        // The shared fetch: a network link, or a file bundled with the app
        // (the in-app demo's). Throws on a failure, said below.
        if (uri != null) bytes = await PdfViewerScreen.fetch(uri);
      }
      if (!context.mounted) return;
      if (bytes == null) {
        AppDialogs.toast(context, 'This document could not be downloaded.', success: false);
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${document.attachment.fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}');
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], subject: document.label));
    } on ApiException catch (e) {
      if (context.mounted) AppDialogs.toast(context, e.message(), success: false);
    } catch (_) {
      if (context.mounted) AppDialogs.toast(context, 'This document could not be downloaded.', success: false);
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  void _openViewer(BuildContext context) {
    final provider = pickedFileImageProvider(bytes: document.attachment.bytes, path: document.attachment.localPath);
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _DocumentViewer(title: document.label, provider: provider),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _styleFor(document.attachment.category);
    final category = document.attachment.category;
    final isImage = document.attachment.category == AttachmentCategory.image;
    final localImage = pickedFileImageProvider(bytes: document.attachment.bytes, path: document.attachment.localPath);
    final canPreview = isImage && localImage != null;

    // A copy that lives only on the server opens through a short-lived
    // signed link (GET /citizen/papeles/{id}/download).
    final isRemote = _isRemote;
    const w = _FileThumb.width;
    const h = _FileThumb.height;
    return InkWell(
      onTap: canPreview
          ? () => _openViewer(context)
          : _isPdf && PdfViewerScreen.supported && _hasLocalCopy
          ? () => _openLocalPdf(context)
          : isRemote
          ? () => _openRemote(context)
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(
          children: [
            _FileThumb(
              category: category,
              // A picture's own thumbnail, as on the website.
              child: localImage != null && isImage
                  ? Image(image: localImage, width: w, height: h, fit: BoxFit.cover)
                  : _thumb == null
                  ? null
                  : FutureBuilder<String?>(
                      future: _thumb,
                      builder: (context, snap) => snap.data == null
                          ? Icon(s.icon, size: 20, color: s.fg)
                          : appImage(
                              snap.data!,
                              width: w,
                              height: h,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Icon(s.icon, size: 20, color: s.fg),
                            ),
                    ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    document.label,
                    style: AppTypography.bodyText.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    document.attachment.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelText.copyWith(fontWeight: FontWeight.w400, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _moduleTag(document.origin, dokyu: _isDokyu),
                      if (document.serviceName != null) _tag(document.serviceName!),
                      // The office's review, as the website's Documents on File shows it.
                      if (document.status != null) StatusChip.request(document.status!, small: true),
                      Text(
                        '${document.attachment.category.shortLabel} · ${DateFormat('MMM d, y').format(document.uploadedAt)}',
                        style: AppTypography.fine.copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (isRemote || canPreview || document.attachment.localPath != null) ...[
              const SizedBox(width: AppSpacing.sm),
              IconButton(
                tooltip: 'Download',
                onPressed: _downloading ? null : () => _download(context),
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(AppSizes.minTouchTarget),
                  backgroundColor: AppColors.surface,
                  side: const BorderSide(color: AppColors.slate200),
                  shape: const CircleBorder(),
                ),
                icon: _downloading
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.download_rounded, size: 20, color: AppColors.brand600),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Same simple InteractiveViewer pattern as every other in-app document/ID
/// viewer (see RequirementUploader's own _AttachmentImageViewer). [provider] is null when this document's bytes
/// weren't persisted across an app restart (see Attachment's own doc
/// comment on why `bytes` is excluded from JSON) — shown as a plain
/// message instead of crashing.
class _DocumentViewer extends StatelessWidget {
  final String title;
  final ImageProvider? provider;
  const _DocumentViewer({required this.title, required this.provider});

  @override
  Widget build(BuildContext context) =>
      ImageViewerScaffold(title: title, image: provider, semanticLabel: title);
}
