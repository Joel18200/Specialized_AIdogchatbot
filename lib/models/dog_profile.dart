import 'package:hive/hive.dart';
part 'dog_profile.g.dart';

@HiveType(typeId: 1)
class DogProfile extends HiveObject {
  @HiveField(0)
  String name;

  @HiveField(1)
  String breed;

  @HiveField(2)
  int age;

  @HiveField(3)
  String notes;

  DogProfile({
    required this.name,
    required this.breed,
    required this.age,
    this.notes = '',
  });
}
