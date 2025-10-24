import 'package:hive/hive.dart';
import '../models/dog_profile.dart';
import '../models/message.dart';

class LocalStorageService {
  final Box<DogProfile> _profileBox = Hive.box<DogProfile>('dog_profiles');
  final Box<Message> _messageBox = Hive.box<Message>('messages');

  // ----------------- Dog Profiles -----------------

  List<DogProfile> getProfiles() => _profileBox.values.toList();

  Future<void> saveProfile(DogProfile profile) async {
    await _profileBox.add(profile);
  }

  Future<void> updateProfile(int index, DogProfile profile) async {
    await _profileBox.putAt(index, profile);
  }

  Future<void> deleteProfile(int index) async {
    await _profileBox.deleteAt(index);
  }

  // ----------------- Messages -----------------

  List<Message> getMessages() => _messageBox.values.toList();

  Future<void> saveMessage(Message msg) async {
    await _messageBox.add(msg);
  }

  Future<void> clearMessages() async {
    await _messageBox.clear();
  }
}
