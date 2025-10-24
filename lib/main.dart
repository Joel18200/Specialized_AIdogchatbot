import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'models/dog_profile.dart';
import 'models/message.dart';
import 'models/chat_session.dart';
import 'providers/chat_provider.dart';
import 'screens/chat_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load environment variables (for Groq API key)
  await dotenv.load(fileName: "assets/.env");

  // Initialize Hive
  await Hive.initFlutter();

  // Register Hive adapters
  Hive.registerAdapter(DogProfileAdapter());
  Hive.registerAdapter(MessageAdapter());
  Hive.registerAdapter(SenderAdapter());
  Hive.registerAdapter(ChatSessionAdapter()); // NEW - Chat session adapter

  // Open Hive boxes
  await Hive.openBox<DogProfile>('dog_profiles');
  await Hive.openBox<Message>('messages');
  await Hive.openBox<ChatSession>('chat_sessions'); // NEW - Chat sessions box

  // Run the app with Provider
  runApp(const DogChatApp());
}

class DogChatApp extends StatelessWidget {
  const DogChatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ChatProvider()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'PawAI 🐾',
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: Colors.teal,
          brightness: Brightness.light,
        ),
        home: const ChatScreen(),
      ),
    );
  }
}