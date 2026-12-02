import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

/// The image behind a media URL: the network, or, for an `asset:` URL, a
/// picture bundled with the app.
///
/// Only the in-app demo backend (lib/demo/) sends `asset:` URLs, for the
/// photos of its sample posts, events, banners and profile: there is no
/// server to load them from. A real server never does, so a real build
/// loads every picture from the network exactly as before.
ImageProvider appImageProvider(String url) =>
    url.startsWith(_assetScheme) ? AssetImage(url.substring(_assetScheme.length)) : NetworkImage(url);

/// Whether [url] is a bundled picture rather than a download.
bool isBundledImage(String url) => url.startsWith(_assetScheme);

const _assetScheme = 'asset:';

/// [Image.network], for a URL that may be a bundled `asset:` picture (see
/// [appImageProvider]). Same parameters as the call sites use.
Widget appImage(
  String url, {
  Key? key,
  BoxFit? fit,
  double? width,
  double? height,
  Alignment alignment = Alignment.center,
  int? cacheWidth,
  int? cacheHeight,
  String? semanticLabel,
  bool excludeFromSemantics = false,
  ImageFrameBuilder? frameBuilder,
  ImageLoadingBuilder? loadingBuilder,
  ImageErrorWidgetBuilder? errorBuilder,
  FilterQuality filterQuality = FilterQuality.medium,
  bool gaplessPlayback = false,
}) {
  final provider = ResizeImage.resizeIfNeeded(cacheWidth, cacheHeight, appImageProvider(url));
  return Image(
    key: key,
    image: provider,
    fit: fit,
    width: width,
    height: height,
    alignment: alignment,
    semanticLabel: semanticLabel,
    excludeFromSemantics: excludeFromSemantics,
    frameBuilder: frameBuilder,
    loadingBuilder: isBundledImage(url) ? null : loadingBuilder,
    errorBuilder: errorBuilder,
    filterQuality: filterQuality,
    gaplessPlayback: gaplessPlayback,
  );
}

/// A link another app (or the browser) can open. A bundled `asset:` file
/// (the demo's sample papers, lib/demo/demo_files.dart) has no address
/// outside the app; on the web it is served beside the app at
/// `assets/<its asset path>`, so the browser's own viewer opens it there.
/// Every other link is returned as it is.
Uri launchableUri(Uri uri) {
  if (uri.scheme != 'asset' || !kIsWeb) return uri;
  return Uri.base.resolve('assets/${uri.path}');
}
