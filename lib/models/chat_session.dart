import 'package:hive/hive.dart';
import 'message.dart';

part 'chat_session.g.dart';

@HiveType(typeId: 4)
class ChatSession extends HiveObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String title;

  @HiveField(2)
  DateTime createdAt;

  @HiveField(3)
  DateTime updatedAt;

  @HiveField(4)
  List<String> messageIds; // Store message IDs instead of full messages

  @HiveField(5)
  String mode;

  ChatSession({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.messageIds,
    this.mode = 'Care',
  });

  // Generate a title from the first user message
  static String generateTitle(String firstMessage) {
    if (firstMessage.length <= 30) {
      return firstMessage;
    }
    return '${firstMessage.substring(0, 30)}...';
  }

  // Update the session's updated timestamp
  void updateTimestamp() {
    updatedAt = DateTime.now();
  }
}