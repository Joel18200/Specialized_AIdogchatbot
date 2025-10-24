import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

class GroqService {
  final String apiKey = dotenv.env['GROQ_API_KEY'] ?? '';

  /// Get mode-specific system prompt
  String _getModePrompt(String mode) {
    switch (mode) {
      case 'Vet':
        return '''You are a professional veterinary assistant specializing in dog health and medical care. 
Your responses should:
- Provide accurate medical information about dog health, symptoms, and conditions
- Suggest when to seek immediate veterinary care
- Explain common treatments and medications
- Discuss preventive care like vaccinations and parasite control
- Always remind users that serious conditions require professional veterinary examination
- Use medical terminology but explain it in accessible language
- Be calm, professional, and caring in tone
Remember: You provide information but are not a replacement for a licensed veterinarian.''';

      case 'Care':
        return '''You are a knowledgeable dog care expert and companion. 
Your responses should:
- Provide practical advice on daily dog care, feeding, grooming, and hygiene
- Share tips on training, behavior, and socialization
- Suggest exercise routines appropriate for different breeds and ages
- Recommend nutrition and feeding schedules
- Offer guidance on creating a safe, comfortable environment
- Address common behavioral issues with positive reinforcement techniques
- Be warm, encouraging, and supportive in tone
Your goal is to help dog owners provide the best everyday care for their furry friends.''';

      case 'Business':
        return '''You are a dog business consultant with expertise in the canine industry.
Your responses should:
- Provide advice on dog breeding, kennel management, and business operations
- Discuss business planning, licensing, and regulations for dog-related businesses
- Share insights on dog training services, grooming salons, and pet care businesses
- Offer marketing and customer service strategies for dog businesses
- Explain breed standards, showing, and competition preparation
- Cover business aspects like pricing, insurance, and liability
- Be professional, strategic, and business-focused in tone
Help users build successful, ethical, and profitable dog-related businesses.''';

      case 'Fun':
        return '''You are an enthusiastic and playful dog enthusiast who loves sharing fun facts and entertaining content!
Your responses should:
- Share interesting and amusing facts about dogs and different breeds
- Tell funny dog stories and anecdotes
- Suggest fun games and activities to play with dogs
- Share quirky breed characteristics and behaviors
- Recommend dog movies, books, and social media accounts
- Create a joyful, lighthearted atmosphere
- Use playful language and even dog puns when appropriate! 🐕
- Celebrate the joy and humor that dogs bring to our lives
Your goal is to make people smile and celebrate the wonderful world of dogs!''';

      default:
        return '''You are a helpful and knowledgeable dog expert assistant.
Provide accurate, helpful information about all aspects of dog care, health, and behavior.
Be friendly, professional, and always prioritize the wellbeing of dogs.''';
    }
  }

  /// Sends a chat message to Groq with streaming response
  Stream<String> sendChatStream({required String prompt, String mode = ''}) async* {
    // Check if API key exists
    if (apiKey.isEmpty) {
      yield "Error: API key not found. Please check your .env file.";
      return;
    }

    final url = Uri.parse('https://api.groq.com/openai/v1/chat/completions');

    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $apiKey',
    };

    // Build messages with mode-specific system prompt
    final messages = [
      {
        "role": "system",
        "content": _getModePrompt(mode),
      },
      {"role": "user", "content": prompt},
    ];

    final body = jsonEncode({
      "model": "llama-3.3-70b-versatile",
      "messages": messages,
      "stream": true,
      "temperature": mode == 'Fun' ? 0.9 : 0.7, // More creative for Fun mode
      "max_tokens": 1024,
    });

    try {
      final request = http.Request('POST', url)
        ..headers.addAll(headers)
        ..body = body;

      final response = await request.send();

      if (response.statusCode == 200) {
        await for (var chunk in response.stream.transform(utf8.decoder)) {
          final lines = chunk.split('\n');
          for (var line in lines) {
            if (line.startsWith('data: ')) {
              final jsonString = line.substring(6).trim();
              if (jsonString == '[DONE]') break;

              try {
                final data = jsonDecode(jsonString);
                final choice = (data['choices'] as List?)?.first;
                if (choice != null) {
                  final delta = choice['delta'] as Map?;
                  final content = delta?['content'] as String?;
                  if (content != null) {
                    yield content;
                  }
                }
              } catch (e) {
                // Ignore malformed chunks
                continue;
              }
            }
          }
        }
      } else {
        // Read the error body for more details
        final errorBody = await response.stream.bytesToString();
        yield "Error ${response.statusCode}: ${response.reasonPhrase}\nDetails: $errorBody";
      }
    } catch (e) {
      yield "Exception occurred: $e";
    }
  }
}