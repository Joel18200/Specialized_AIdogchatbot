import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/message.dart';
import '../models/chat_session.dart';
import '../models/dog_profile.dart';
import '../services/groq_service.dart';

class ChatProvider extends ChangeNotifier {
  final GroqService _groq = GroqService();

  List<Message> messages = [];
  List<ChatSession> _chatSessions = [];
  ChatSession? _currentSession;
  DogProfile? dogProfile;
  bool isTyping = false;

  List<ChatSession> get chatSessions => _chatSessions;
  ChatSession? get currentSession => _currentSession;

  late Box<ChatSession> _sessionBox;
  late Box<Message> _messageBox;
  late Box<DogProfile> _profileBox;

  // ----------------- Load initial data -----------------
  Future<void> loadInitialData() async {
    try {
      _sessionBox = Hive.box<ChatSession>('chat_sessions');
      _messageBox = Hive.box<Message>('messages');
      _profileBox = Hive.box<DogProfile>('dog_profiles');

      // Load dog profile
      final profiles = _profileBox.values.toList();
      if (profiles.isNotEmpty) dogProfile = profiles.first;

      // Load all sessions
      _chatSessions = _sessionBox.values.toList();
      _chatSessions.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

      // Load the most recent session or create a new one
      if (_chatSessions.isEmpty) {
        await createNewChat();
      } else {
        _currentSession = _chatSessions.first;
        _loadMessagesForCurrentSession();
      }

      print('=== Hive Debug ===');
      print('Sessions loaded: ${_chatSessions.length}');
      print('Messages loaded: ${messages.length}');
      print('Dog profile: ${dogProfile?.name ?? "None"}');
      print('==================');

      notifyListeners();
    } catch (e) {
      print('Error loading initial data: $e');
    }
  }

  void _loadMessagesForCurrentSession() {
    if (_currentSession == null) {
      messages = [];
      return;
    }

    messages = [];
    for (String messageId in _currentSession!.messageIds) {
      final msg = _messageBox.get(messageId);
      if (msg != null) {
        messages.add(msg);
      }
    }
  }

  // ----------------- Create new chat -----------------
  Future<void> createNewChat() async {
    final newSession = ChatSession(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'New Chat',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      messageIds: [],
      mode: 'Care',
    );

    await _sessionBox.put(newSession.id, newSession);
    _chatSessions.insert(0, newSession);
    _currentSession = newSession;
    messages = [];

    notifyListeners();
  }

  // ----------------- Switch to session -----------------
  Future<void> switchToSession(String sessionId) async {
    final session = _chatSessions.firstWhere((s) => s.id == sessionId);
    _currentSession = session;
    _loadMessagesForCurrentSession();
    notifyListeners();
  }

  // ----------------- Delete session -----------------
  Future<void> deleteSession(String sessionId) async {
    // Delete all messages in this session
    final session = _chatSessions.firstWhere((s) => s.id == sessionId);
    for (String messageId in session.messageIds) {
      await _messageBox.delete(messageId);
    }

    await _sessionBox.delete(sessionId);
    _chatSessions.removeWhere((s) => s.id == sessionId);

    if (_currentSession?.id == sessionId) {
      if (_chatSessions.isEmpty) {
        await createNewChat();
      } else {
        await switchToSession(_chatSessions.first.id);
      }
    }

    notifyListeners();
  }

  // ----------------- Rename session -----------------
  Future<void> renameSession(String sessionId, String newTitle) async {
    final session = _chatSessions.firstWhere((s) => s.id == sessionId);
    session.title = newTitle;
    session.updateTimestamp();
    await _sessionBox.put(sessionId, session);
    notifyListeners();
  }

  // ----------------- Search sessions -----------------
  List<ChatSession> searchSessions(String query) {
    if (query.isEmpty) return _chatSessions;

    final lowerQuery = query.toLowerCase();
    return _chatSessions.where((session) {
      // Search in title
      if (session.title.toLowerCase().contains(lowerQuery)) {
        return true;
      }
      // Search in messages
      for (String messageId in session.messageIds) {
        final msg = _messageBox.get(messageId);
        if (msg != null && msg.text.toLowerCase().contains(lowerQuery)) {
          return true;
        }
      }
      return false;
    }).toList();
  }

  // ----------------- Send message with mode (Groq Streaming) -----------------
  Future<void> sendUserMessageWithMode(String text, String mode) async {
    if (_currentSession == null) return;

    // Add user message
    final userMsg = Message(text: text, sender: Sender.user);
    final userMsgId = DateTime.now().millisecondsSinceEpoch.toString() + '_user';
    await _messageBox.put(userMsgId, userMsg);

    messages.add(userMsg);
    _currentSession!.messageIds.add(userMsgId);

    // Auto-generate title from first message
    if (_currentSession!.messageIds.length == 1) {
      _currentSession!.title = ChatSession.generateTitle(text);
    }

    _currentSession!.updateTimestamp();
    _currentSession!.mode = mode;
    await _sessionBox.put(_currentSession!.id, _currentSession!);

    // Sort sessions to bring current to top
    _chatSessions.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    notifyListeners();

    isTyping = true;
    notifyListeners();

    // Build prompt safely
    String fullPrompt = text;
    if (mode.isNotEmpty) fullPrompt = "Mode: $mode\n$text";

    if (dogProfile != null) {
      fullPrompt +=
      "\nDog profile: Name=${dogProfile!.name}, Breed=${dogProfile!.breed}, Age=${dogProfile!.age}, Notes=${dogProfile!.notes}";
    }

    // Add live streaming bot message
    final botMsg = Message(text: "", sender: Sender.bot);
    messages.add(botMsg);
    notifyListeners();

    try {
      print('🔍 Sending to Groq API...');
      print('Prompt: $fullPrompt');

      final stream = _groq.sendChatStream(prompt: fullPrompt, mode: mode);
      bool hasContent = false;

      await for (final chunk in stream) {
        print('📦 Received chunk: $chunk');

        // Check if this is an error message
        if (chunk.startsWith('Error') || chunk.startsWith('Exception')) {
          botMsg.text = chunk;
          notifyListeners();
          break;
        }

        // Append safely only if chunk is non-empty
        if (chunk.trim().isNotEmpty) {
          botMsg.text += chunk;
          hasContent = true;
          notifyListeners();
        }
      }

      if (!hasContent && botMsg.text.isEmpty) {
        botMsg.text = "No response received from the API. Please check your internet connection and API key.";
      }

      // Save bot message
      final botMsgId = DateTime.now().millisecondsSinceEpoch.toString() + '_bot';
      await _messageBox.put(botMsgId, botMsg);
      _currentSession!.messageIds.add(botMsgId);
      _currentSession!.updateTimestamp();
      await _sessionBox.put(_currentSession!.id, _currentSession!);

      print('✅ Message saved to storage');

    } catch (e) {
      print('❌ Error in chat provider: $e');
      botMsg.text = "Error: $e\n\nPlease check:\n1. Internet connection\n2. API key in .env file\n3. Console logs for details";
      notifyListeners();

      final botMsgId = DateTime.now().millisecondsSinceEpoch.toString() + '_bot';
      await _messageBox.put(botMsgId, botMsg);
      _currentSession!.messageIds.add(botMsgId);
      await _sessionBox.put(_currentSession!.id, _currentSession!);
    } finally {
      isTyping = false;
      notifyListeners();
    }
  }

  // ----------------- Clear current chat -----------------
  Future<void> clearAllMessages() async {
    if (_currentSession == null) return;

    // Delete all messages
    for (String messageId in _currentSession!.messageIds) {
      await _messageBox.delete(messageId);
    }

    messages.clear();
    _currentSession!.messageIds.clear();
    _currentSession!.updateTimestamp();
    await _sessionBox.put(_currentSession!.id, _currentSession!);
    notifyListeners();
  }

  // ----------------- Update dog profile -----------------
  Future<void> saveOrUpdateDogProfile(DogProfile profile) async {
    if (dogProfile == null) {
      await _profileBox.add(profile);
    } else {
      final profiles = _profileBox.values.toList();
      final index = profiles.indexOf(dogProfile!);
      if (index >= 0) {
        await _profileBox.putAt(index, profile);
      }
    }
    dogProfile = profile;
    notifyListeners();
  }
}