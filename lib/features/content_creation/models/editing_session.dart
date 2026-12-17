import 'dart:convert';


import 'annotation.dart';
import 'edit_config.dart';

class MediaItem {
  MediaItem({
    required this.id,
    required this.path,
    required this.isVideo,
    EditConfig? config,
    this.coverPath,
    List<Annotation>? annotations,
  })  : config = config ?? EditConfig(),
        annotations = annotations ?? [];

  final String id;
  final String path; // local file path
  final bool isVideo;
  EditConfig config;
  List<Annotation> annotations;
  String? coverPath;

  Map<String, dynamic> toJson() => {
        'id': id,
        'path': path,
        'isVideo': isVideo,
        'config': config.toJson(),
        'annotations': annotations.map((a) => a.toJson()).toList(),
        'coverPath': coverPath,
      };

  factory MediaItem.fromJson(Map<String, dynamic> json) => MediaItem(
        id: json['id'] as String,
        path: json['path'] as String,
        isVideo: json['isVideo'] == true,
        config: EditConfig.fromJson(Map<String, dynamic>.from(json['config'] as Map? ?? {})),
        annotations: (json['annotations'] as List? ?? const [])
            .whereType<Map>()
            .map((m) => Annotation.fromJson(Map<String, dynamic>.from(m)))
            .toList(),
        coverPath: json['coverPath'] as String?,
      );
}

class EditingSession {
  EditingSession({required this.id, this.caption = '', this.location = '', this.userTags = const []});

  final String id;
  final List<MediaItem> items = [];
  String caption;
  String location;
  List<String> userTags;
  bool asStory = false;

  Map<String, dynamic> toJson() => {
        'id': id,
        'caption': caption,
        'location': location,
        'userTags': userTags,
        'asStory': asStory,
        'items': items.map((i) => i.toJson()).toList(),
      };

  factory EditingSession.fromJson(Map<String, dynamic> json) {
    final s = EditingSession(
      id: json['id'] as String,
      caption: json['caption'] as String? ?? '',
      location: json['location'] as String? ?? '',
      userTags: (json['userTags'] as List? ?? const []).map((e) => e.toString()).toList(),
    );
    s.asStory = json['asStory'] == true;
    s.items.addAll((json['items'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => MediaItem.fromJson(Map<String, dynamic>.from(m))));
    return s;
  }

  String encode() => jsonEncode(toJson());
  static EditingSession decode(String raw) => EditingSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
