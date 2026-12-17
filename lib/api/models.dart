String s(dynamic value) => value == null ? '' : value.toString();

int i(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(s(value)) ?? 0;
}

DateTime? date(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString())?.toLocal();
}

class Author {
  const Author({
    required this.id,
    required this.username,
    required this.fullName,
    required this.avatar,
  });

  final String id;
  final String username;
  final String fullName;
  final String avatar;

  factory Author.fromJson(dynamic json) {
    if (json is Map) {
      final id = s(json['userId']).isNotEmpty ? s(json['userId']) : s(json['username']);
      final username = s(json['username']).isNotEmpty ? s(json['username']) : id;
      final avatar = s(json['profilePicture']);
      return Author(
        id: id.isEmpty ? 'anonymous' : id,
        username: username,
        fullName: s(json['fullName']).isNotEmpty ? s(json['fullName']) : username,
        avatar: avatar,
      );
    }
    final id = s(json);
    return Author(
      id: id.isEmpty ? 'anonymous' : id,
      username: id.isEmpty ? 'anonymous' : id,
      fullName: id.isEmpty ? 'anonymous' : id,
      avatar: '',
    );
  }

  Map<String, dynamic> toJson() => {
        'userId': id,
        'username': username,
        'fullName': fullName,
        'profilePicture': avatar,
      };
}

class Post {
  Post({
    required this.postId,
    required this.author,
    required this.caption,
    required this.mediaUri,
    required this.likesCount,
    required this.commentsCount,
    this.createdAt,
    this.communityName,
    this.communitySlug,
  });

  final String postId;
  Author author;
  final String caption;
  final String mediaUri;
  int likesCount;
  int commentsCount;
  final DateTime? createdAt;
  final String? communityName;
  final String? communitySlug;

  bool get isVideo {
    final uri = mediaUri.toLowerCase();
    return uri.contains('.mp4') ||
        uri.contains('.webm') ||
        uri.contains('.mov') ||
        uri.contains('/video/upload/');
  }

  factory Post.fromJson(Map<String, dynamic> json) => Post(
        postId: s(json['postId']).isNotEmpty ? s(json['postId']) : s(json['id']),
        author: Author.fromJson(json['authorId'] ?? json['user'] ?? json['userId']),
        caption: s(json['caption']),
        mediaUri: s(json['mediaUri']),
        likesCount: i(json['likesCount'] ?? json['likes']),
        commentsCount: i(json['commentsCount']),
        createdAt: date(json['createdAt'] ?? json['timestamp']),
        communityName: json['communityName'] == null ? null : s(json['communityName']),
        communitySlug: json['communitySlug'] == null ? null : s(json['communitySlug']),
      );

  static List<Post> list(dynamic data) {
    final items = data is List ? data : (data is Map ? data['posts'] : null);
    if (items is! List) return const [];
    return items
        .whereType<Map>()
        .map((item) => Post.fromJson(Map<String, dynamic>.from(item)))
        .where((post) => post.postId.isNotEmpty)
        .toList();
  }
}

class Profile {
  Profile({
    required this.userId,
    required this.username,
    required this.fullName,
    required this.avatar,
    this.bio = '',
    this.postsCount = 0,
    this.followersCount = 0,
    this.followingCount = 0,
  });

  final String userId;
  final String username;
  final String fullName;
  final String avatar;
  final String bio;
  final int postsCount;
  final int followersCount;
  final int followingCount;

  String get name => fullName.isNotEmpty ? fullName : username;

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
        userId: s(json['userId']).isNotEmpty ? s(json['userId']) : s(json['username']),
        username: s(json['username']),
        fullName: s(json['fullName']),
        avatar: s(json['profilePicture']),
        bio: s(json['bio']),
        postsCount: i(json['postsCount']),
        followersCount: i(json['followersCount']),
        followingCount: i(json['followingCount']),
      );

  Author get asAuthor =>
      Author(id: userId, username: username, fullName: name, avatar: avatar);
}

class NotificationItem {
  NotificationItem({
    required this.id,
    required this.type,
    required this.actorId,
    required this.actorUsername,
    required this.actorAvatar,
    required this.text,
    this.postId,
    this.read = false,
    this.createdAt,
  });

  final String id;
  final String type;
  final String actorId;
  final String actorUsername;
  final String actorAvatar;
  final String text;
  final String? postId;
  bool read;
  final DateTime? createdAt;

  factory NotificationItem.fromJson(Map<String, dynamic> json) => NotificationItem(
        id: s(json['notificationId'] ?? json['id']),
        type: s(json['type']).isEmpty ? 'like' : s(json['type']),
        actorId: s(json['actorId']),
        actorUsername: s(json['actorUsername']),
        actorAvatar: s(json['actorAvatar']),
        text: s(json['text'] ?? json['message']),
        postId: json['postId'] == null ? null : s(json['postId']),
        read: json['read'] == true || json['isRead'] == true,
        createdAt: date(json['createdAt']),
      );
}

class Community {
  Community({
    required this.id,
    required this.name,
    required this.slug,
    this.description = '',
    this.profileImage = '',
    this.bannerImage = '',
    this.category = '',
    this.visibility = 'PUBLIC',
    this.memberCount = 0,
    this.joined = false,
    this.creatorId = '',
    this.currentUserRole,
  });

  final String id;
  final String name;
  final String slug;
  final String description;
  final String profileImage;
  final String bannerImage;
  final String category;
  final String visibility;
  final int memberCount;
  bool joined;
  final String creatorId;
  final String? currentUserRole;

  factory Community.fromJson(Map<String, dynamic> json) => Community(
        id: s(json['id'] ?? json['communityId']),
        name: s(json['name']),
        slug: s(json['slug']),
        description: s(json['description']),
        profileImage: s(json['profileImage']),
        bannerImage: s(json['bannerImage']),
        category: s(json['category']),
        visibility: s(json['visibility']).isEmpty ? 'PUBLIC' : s(json['visibility']),
        memberCount: i(json['memberCount']),
        joined: json['joined'] == true,
        creatorId: s(json['creatorId']),
        currentUserRole: json['currentUserRole'] == null ? null : s(json['currentUserRole']),
      );

  static List<Community> list(dynamic data) {
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((item) => Community.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }
}

class Conversation {
  Conversation({
    required this.conversationId,
    required this.otherUserId,
    this.lastMessage = '',
    this.lastMessageAt,
    this.lastMessageSenderId = '',
  });

  final String conversationId;
  final String otherUserId;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final String lastMessageSenderId;

  factory Conversation.fromJson(Map<String, dynamic> json) => Conversation(
        conversationId: s(json['conversationId'] ?? json['id']),
        otherUserId: s(json['otherUserId'] ?? json['userId']),
        lastMessage: s(json['lastMessage']),
        lastMessageAt: date(json['lastMessageAt'] ?? json['createdAt']),
        lastMessageSenderId: s(json['lastMessageSenderId']),
      );
}

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.text,
    required this.mine,
    required this.senderId,
    this.createdAt,
    this.read = false,
    this.readAt,
  });

  final String id;
  final String text;
  final bool mine;
  final String senderId;
  final DateTime? createdAt;
  final bool read;
  final DateTime? readAt;

  factory ChatMessage.fromJson(Map<String, dynamic> json, String me) {
    final from = s(json['fromUser'] ?? json['from'] ?? json['senderId'] ?? json['userId']);
    final text = s(
      json['message'] ?? json['text'] ?? json['content'] ?? json['messageText'] ?? json['body'],
    );
    final readRaw = json['read'] ?? json['isRead'] ?? json['readByReceiver'];
    return ChatMessage(
      id: s(json['messageId'] ?? json['id']),
      text: text,
      mine: from == me || (json['fromUser'] == me),
      senderId: from,
      createdAt: date(json['createdAt'] ?? json['timestamp'] ?? json['sentAt']),
      read: readRaw == true || readRaw == 'true' || readRaw == 1,
      readAt: date(json['readAt']),
    );
  }
}

class ChatReadReceipt {
  const ChatReadReceipt({
    required this.conversationId,
    required this.messageId,
  });

  final String conversationId;
  final String messageId;
}

class Story {
  Story({
    required this.id,
    required this.userId,
    required this.username,
    required this.avatar,
    required this.mediaUri,
    this.createdAt,
    this.expiresAt,
  });

  final String id;
  final String userId;
  final String username;
  final String avatar;
  final String mediaUri;
  final DateTime? createdAt;
  final DateTime? expiresAt;

  bool get isExpired {
    final now = DateTime.now();
    if (expiresAt != null) return now.isAfter(expiresAt!);
    if (createdAt != null) return now.difference(createdAt!) >= const Duration(hours: 24);
    return false;
  }

  factory Story.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map ? json['user'] as Map : const {};
    final userId = s(json['userId'] ?? user['userId']);
    return Story(
      id: s(json['storyId'] ?? json['id']),
      userId: userId,
      username: s(user['username'] ?? json['username']).isEmpty
          ? userId
          : s(user['username'] ?? json['username']),
      avatar: s(user['profilePicture'] ?? json['profilePicture']),
      mediaUri: s(json['mediaUri'] ?? json['imageUrl'] ?? json['url']),
      createdAt: date(json['createdAt']),
      expiresAt: date(json['expiresAt']),
    );
  }
}
