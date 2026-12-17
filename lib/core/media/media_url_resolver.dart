/// Resolves media URLs returned by the backend.
///
/// Cloudinary upload and processing stay on the backend. This resolver applies
/// lightweight delivery transformations for images/posters while keeping
/// direct MP4 URLs for videos so HTTP Range (206) streaming stays fast.
class CloudinaryMediaResolver {
  const CloudinaryMediaResolver();

  /// Returns the URL to render, or null when it is missing or invalid.
  ///
  /// For Cloudinary image URLs without an existing transformation, injects
  /// `f_auto,q_auto,w_1080` so multi-MB PNGs are delivered as ~200 KB WebP/JPEG.
  String? resolveDisplayUrl(String? raw, {int maxWidth = 1080}) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) return null;
    if (!value.startsWith('http://') &&
        !value.startsWith('https://') &&
        !value.startsWith('assets/')) {
      return null;
    }
    if (!isVideo(value) &&
        value.contains('res.cloudinary.com') &&
        value.contains('/image/upload/') &&
        !value.contains('/image/upload/f_') &&
        !value.contains('/image/upload/q_')) {
      return value.replaceFirst(
        '/image/upload/',
        '/image/upload/f_auto,q_auto,w_$maxWidth/',
      );
    }
    return value;
  }

  /// Thumbnail URL. For Cloudinary video URLs, derives a JPEG poster frame
  /// (`so_0,f_jpg,q_auto,w_<maxWidth>` + `.jpg`) so video posts show a real thumbnail.
  String? resolveThumbnailUrl(String? raw, {int maxWidth = 720}) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) return null;
    if (!isVideo(value)) {
      return resolveDisplayUrl(value, maxWidth: maxWidth);
    }

    if (value.contains('res.cloudinary.com') &&
        value.contains('/video/upload/')) {
      var thumb = value;
      if (!thumb.contains('/video/upload/so_')) {
        thumb = thumb.replaceFirst(
          '/video/upload/',
          '/video/upload/so_0,f_jpg,q_auto,w_$maxWidth/',
        );
      }
      thumb = thumb.replaceFirst(
        RegExp(r'\.(mp4|mov|webm|m4v)(\?.*)?$', caseSensitive: false),
        '.jpg\$2',
      );
      return thumb;
    }
    return null;
  }

  /// Fallback used when the display URL fails to load.
  String? resolveFallbackUrl(String? raw) => null;

  bool isVideo(String? raw) {
    final value = (raw ?? '').toLowerCase();
    return value.contains('/video/upload/') ||
        value.endsWith('.mp4') ||
        value.endsWith('.webm') ||
        value.endsWith('.mov') ||
        value.endsWith('.m4v');
  }

  bool isValid(String? raw) => resolveDisplayUrl(raw) != null;

  /// Strips query parameters before logging so signed params are never logged.
  String redactForLog(String? raw) {
    final value = (raw ?? '').trim();
    if (value.isEmpty) return '<empty>';
    final q = value.indexOf('?');
    return q == -1 ? value : '${value.substring(0, q)}?<redacted>';
  }
}
