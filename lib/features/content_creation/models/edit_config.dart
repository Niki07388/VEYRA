/// Per-media editing configuration. Non-destructive.
class EditConfig {
  EditConfig();

  // Transform
  double cropLeft = 0;
  double cropTop = 0;
  double cropRight = 1;
  double cropBottom = 1;
  double rotation = 0; // degrees
  bool flipH = false;
  bool flipV = false;
  double straighten = 0;

  // Adjustments 0..1 or -1..1
  double brightness = 0; // -1..1
  double contrast = 0;
  double saturation = 0;
  double exposure = 0;
  double highlights = 0;
  double shadows = 0;
  double temperature = 0;
  double tint = 0;
  double sharpness = 0;
  double fade = 0;
  double vignette = 0;
  double grain = 0;
  double blur = 0;

  // Filter
  String filter = 'original';
  double filterIntensity = 1;

  // Video (metadata only; export uses original unless trim supported)
  double trimStart = 0;
  double trimEnd = 1;

  Map<String, dynamic> toJson() => {
        'cropLeft': cropLeft,
        'cropTop': cropTop,
        'cropRight': cropRight,
        'cropBottom': cropBottom,
        'rotation': rotation,
        'flipH': flipH,
        'flipV': flipV,
        'straighten': straighten,
        'brightness': brightness,
        'contrast': contrast,
        'saturation': saturation,
        'exposure': exposure,
        'highlights': highlights,
        'shadows': shadows,
        'temperature': temperature,
        'tint': tint,
        'sharpness': sharpness,
        'fade': fade,
        'vignette': vignette,
        'grain': grain,
        'blur': blur,
        'filter': filter,
        'filterIntensity': filterIntensity,
        'trimStart': trimStart,
        'trimEnd': trimEnd,
      };

  factory EditConfig.fromJson(Map<String, dynamic> json) {
    final c = EditConfig();
    c.cropLeft = (json['cropLeft'] as num?)?.toDouble() ?? 0;
    c.cropTop = (json['cropTop'] as num?)?.toDouble() ?? 0;
    c.cropRight = (json['cropRight'] as num?)?.toDouble() ?? 1;
    c.cropBottom = (json['cropBottom'] as num?)?.toDouble() ?? 1;
    c.rotation = (json['rotation'] as num?)?.toDouble() ?? 0;
    c.flipH = json['flipH'] == true;
    c.flipV = json['flipV'] == true;
    c.straighten = (json['straighten'] as num?)?.toDouble() ?? 0;
    c.brightness = (json['brightness'] as num?)?.toDouble() ?? 0;
    c.contrast = (json['contrast'] as num?)?.toDouble() ?? 0;
    c.saturation = (json['saturation'] as num?)?.toDouble() ?? 0;
    c.exposure = (json['exposure'] as num?)?.toDouble() ?? 0;
    c.highlights = (json['highlights'] as num?)?.toDouble() ?? 0;
    c.shadows = (json['shadows'] as num?)?.toDouble() ?? 0;
    c.temperature = (json['temperature'] as num?)?.toDouble() ?? 0;
    c.tint = (json['tint'] as num?)?.toDouble() ?? 0;
    c.sharpness = (json['sharpness'] as num?)?.toDouble() ?? 0;
    c.fade = (json['fade'] as num?)?.toDouble() ?? 0;
    c.vignette = (json['vignette'] as num?)?.toDouble() ?? 0;
    c.grain = (json['grain'] as num?)?.toDouble() ?? 0;
    c.blur = (json['blur'] as num?)?.toDouble() ?? 0;
    c.filter = (json['filter'] as String?) ?? 'original';
    c.filterIntensity = (json['filterIntensity'] as num?)?.toDouble() ?? 1;
    c.trimStart = (json['trimStart'] as num?)?.toDouble() ?? 0;
    c.trimEnd = (json['trimEnd'] as num?)?.toDouble() ?? 1;
    return c;
  }
}
