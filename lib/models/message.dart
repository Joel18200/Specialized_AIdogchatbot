import 'package:hive/hive.dart';
part 'message.g.dart';

@HiveType(typeId: 2)
enum Sender {
  @HiveField(0)
  user,
  @HiveField(1)
  bot,
  @HiveField(2)
  system
}

@HiveType(typeId: 3)
class Message extends HiveObject {
  @HiveField(0)
  String text;

  @HiveField(1)
  Sender sender;

  @HiveField(2)
  DateTime createdAt;

  Message({
    required this.text,
    required this.sender,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
}
