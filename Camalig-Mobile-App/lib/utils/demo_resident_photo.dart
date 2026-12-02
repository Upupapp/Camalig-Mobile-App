import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'app_image.dart';
import '../models/citizen_account.dart';
import '../models/resident_profile.dart';

/// The one place that knows both "where each demo resident's portrait
/// lives" and "which account ids show it" — every avatar call site asks
/// [demoProfileImageFor] instead of re-deriving either fact itself, so
/// there's only one spot to update if an asset ever moves, and one place
/// to extend when a new seeded resident gets a photo.
const String verifiedDemoProfilePhotoAsset = 'assets/images/demo/profile-perlita.jpg';
const String pendingDemoProfilePhotoAsset = 'assets/images/demo/profile-nicanor.jpg';
const String duplicateDemoProfilePhotoAsset = 'assets/images/demo/profile-anacleto.jpg';

/// Every account id that shares a resident's single portrait — the
/// Verified Perlita account and her duplicate registration are the same
/// resident (see MockCatalog.duplicateVerifiedDemoAccount's own doc comment), and
/// likewise both Anacleto Dimaculangan duplicate registrations (see
/// MockCatalog.unverifiedDuplicateAccountA/B) are the same resident.
/// Nicanor has only the one account.
const _profilePhotoAssetByAccountId = {
  'CAM-RES-2024-9002': verifiedDemoProfilePhotoAsset,
  'CAM-RES-2024-9002-DUP': verifiedDemoProfilePhotoAsset,
  'CAM-RES-2024-9001': pendingDemoProfilePhotoAsset,
  'CAM-RES-2026-9003': duplicateDemoProfilePhotoAsset,
  'CAM-RES-2026-9004': duplicateDemoProfilePhotoAsset,
};

/// Every avatar call site shows a photo at a small size (a CircleAvatar of
/// radius 40 at most, i.e. an 80-logical-px circle) — capping decode width
/// here once, centrally, means every one of those sites gets a cheap
/// resized image automatically rather than each holding the source's own
/// full-resolution decode (these seeded portraits are ~2MB/multi-megapixel
/// photos; a real uploaded photo can be just as large). Comfortably above
/// the largest current avatar usage x a high device pixel ratio, without
/// needing every call site to know or pass its own display size.
const int _avatarDecodeWidth = 240;

/// The seeded portrait to show for [account], or null for every other
/// account (which should keep showing its initials, exactly as before).
ImageProvider? demoProfileImageFor(CitizenAccount? account) {
  if (account == null) return null;
  final asset = _profilePhotoAssetByAccountId[account.id];
  if (asset == null) return null;
  return ResizeImage.resizeIfNeeded(_avatarDecodeWidth, null, AssetImage(asset));
}

/// Every avatar call site's actual entry point, in this order:
///
/// 1. [approvedUrl], the photo the LGU approved (`photo.url` in GET
///    /citizen/profile, CitizenSessionService.photo): the same picture the
///    Digital ID shows. Only the Digital ID used to show it, so a resident
///    whose photo went through the LGU saw initials everywhere else
///    (Camalig QA, 2026-10-07).
/// 2. A photo picked on this phone (the camera-icon flow, see
///    ResidentProfileService.updateProfilePhoto), kept only on this device.
/// 3. A demo resident's seeded portrait, then null (initials).
///
/// [personal] is that account's own `ResidentProfile.personal` (pass null
/// only when no ResidentProfileService lookup applies, e.g. a guest). The
/// approved URL is signed and short-lived; call sites pass
/// `onBackgroundImageError` so an expired one falls back quietly.
ImageProvider? profileImageFor(CitizenAccount? account, Individual? personal, {String? approvedUrl}) {
  if (account == null) return null;
  if (approvedUrl != null && approvedUrl.isNotEmpty) {
    return ResizeImage.resizeIfNeeded(_avatarDecodeWidth, null, appImageProvider(approvedUrl));
  }
  final b64 = personal?.photoBytesBase64;
  if (b64 != null && b64.isNotEmpty) {
    try {
      return ResizeImage.resizeIfNeeded(_avatarDecodeWidth, null, MemoryImage(base64Decode(b64)));
    } catch (_) {
      // Corrupt/undecodable — fall through to the seeded portrait below
      // rather than crash the avatar.
    }
  }
  return demoProfileImageFor(account);
}
