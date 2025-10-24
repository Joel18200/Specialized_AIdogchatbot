import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../screens/dog_profile_screen.dart';
import '../providers/chat_provider.dart';
import '../models/message.dart';
import '../models/chat_session.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final FlutterTts _flutterTts = FlutterTts();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  bool _listening = false;
  bool _voiceModeEnabled = false;
  bool _sidebarVisible = true;
  bool _searchMode = false;
  String _selectedMode = 'Care';
  String _selectedVoice = 'default';
  List<Map> _availableVoices = [];
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    final chatProvider = context.read<ChatProvider>();
    chatProvider.loadInitialData();

    _initializeTts();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  Future<void> _initializeTts() async {
    await _flutterTts.setLanguage('en-US');
    await _flutterTts.setPitch(1.1);
    await _flutterTts.setSpeechRate(1.0);
    await _flutterTts.setVolume(1.0);

    try {
      await _flutterTts.setVoice({"name": "en-us-x-sfg-local", "locale": "en-US"});
    } catch (e) {
      print('Could not set specific voice: $e');
    }

    var voices = await _flutterTts.getVoices;
    if (voices != null) {
      setState(() {
        _availableVoices = List<Map>.from(voices);
      });
    }
  }

  @override
  void dispose() {
    _flutterTts.stop();
    _speech.stop();
    _animationController.dispose();
    _focusNode.dispose();
    _controller.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _sendMessage({bool fromVoice = false}) async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final chatProvider = context.read<ChatProvider>();
    _controller.clear();

    await chatProvider.sendUserMessageWithMode(text, _selectedMode);

    if ((_voiceModeEnabled || fromVoice) && chatProvider.messages.isNotEmpty) {
      final lastMsg = chatProvider.messages.last;
      if (lastMsg.sender == Sender.bot) {
        await _speak(lastMsg.text);
      }
    }

    _scrollToBottom();
  }

  Future<void> _speak(String text) async {
    if (_selectedVoice != 'default' && _availableVoices.isNotEmpty) {
      var voice = _availableVoices.firstWhere(
            (v) => v['name'] == _selectedVoice,
        orElse: () => {},
      );
      if (voice.isNotEmpty) {
        await _flutterTts.setVoice({"name": voice['name'], "locale": voice['locale']});
      }
    }
    await _flutterTts.speak(text);
  }

  Future<void> _stopSpeaking() async {
    await _flutterTts.stop();
  }

  Future<void> _listen() async {
    if (!_listening) {
      bool available = await _speech.initialize();
      if (available) {
        setState(() => _listening = true);
        _speech.listen(
          onResult: (val) {
            setState(() => _controller.text = val.recognizedWords);
          },
        );
      }
    } else {
      _speech.stop();
      setState(() => _listening = false);

      if (_controller.text.trim().isNotEmpty) {
        _sendMessage(fromVoice: true);
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.minScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _clearChat() async {
    final chatProvider = context.read<ChatProvider>();
    await _stopSpeaking();
    await chatProvider.clearAllMessages();
  }

  Widget _buildAnimatedGridBackground() {
    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        return CustomPaint(
          painter: GridPainter(_animationController.value),
          size: Size.infinite,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      body: SafeArea(
        child: Row(
          children: [
            // Sidebar
            if (_sidebarVisible) _buildSidebar(),

            // Main Chat Area
            Expanded(
              child: Stack(
                children: [
                  _buildAnimatedGridBackground(),
                  Column(
                    children: [
                      _buildAppBar(),
                      Expanded(
                        child: Consumer<ChatProvider>(
                          builder: (context, chat, _) {
                            return chat.messages.isEmpty
                                ? _buildEmptyState()
                                : _buildMessageList(chat);
                          },
                        ),
                      ),
                      Consumer<ChatProvider>(
                        builder: (context, chat, _) {
                          if (chat.isTyping) return _buildTypingIndicator();
                          return const SizedBox.shrink();
                        },
                      ),
                      _buildInputArea(),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        border: Border(
          right: BorderSide(color: Colors.white.withOpacity(0.1), width: 1),
        ),
      ),
      child: Column(
        children: [
          _buildSidebarHeader(),
          if (_searchMode) _buildSearchBar(),
          Expanded(child: _buildChatList()),
        ],
      ),
    );
  }

  Widget _buildSidebarHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.white.withOpacity(0.1), width: 1),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF00D4FF), Color(0xFF7B2FF7)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.pets, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                'PawAI',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ).merge(GoogleFonts.fredoka()),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final chatProvider = context.read<ChatProvider>();
                    await chatProvider.createNewChat();
                  },
                  icon: const Icon(Icons.add, size: 18),
                  label: Text('New Chat', style: GoogleFonts.fredoka()),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF7B2FF7),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () {
                  setState(() => _searchMode = !_searchMode);
                  if (!_searchMode) _searchController.clear();
                },
                icon: Icon(
                  _searchMode ? Icons.close : Icons.search,
                  color: Colors.white.withOpacity(0.7),
                ),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFF2A2A2A),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.white.withOpacity(0.1), width: 1),
        ),
      ),
      child: TextField(
        controller: _searchController,
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Search chats...',
          hintStyle: TextStyle(
            color: Colors.white.withOpacity(0.4),
            fontSize: 14,
          ).merge(GoogleFonts.fredoka()),
          prefixIcon: Icon(Icons.search, color: Colors.white.withOpacity(0.5), size: 20),
          filled: true,
          fillColor: const Color(0xFF2A2A2A),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
        ),
        onChanged: (value) => setState(() {}),
      ),
    );
  }

  Widget _buildChatList() {
    return Consumer<ChatProvider>(
      builder: (context, chatProvider, _) {
        final sessions = _searchMode && _searchController.text.isNotEmpty
            ? chatProvider.searchSessions(_searchController.text)
            : chatProvider.chatSessions;

        if (sessions.isEmpty) {
          return Center(
            child: Text(
              _searchMode ? 'No chats found' : 'No chats yet',
              style: TextStyle(
                color: Colors.white.withOpacity(0.5),
                fontSize: 14,
              ).merge(GoogleFonts.fredoka()),
            ),
          );
        }

        return ListView.builder(
          itemCount: sessions.length,
          itemBuilder: (context, index) {
            final session = sessions[index];
            final isActive = chatProvider.currentSession?.id == session.id;
            return _buildChatItem(session, isActive);
          },
        );
      },
    );
  }

  Widget _buildChatItem(ChatSession session, bool isActive) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFF2A2A2A) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListTile(
        onTap: () async {
          final chatProvider = context.read<ChatProvider>();
          await chatProvider.switchToSession(session.id);
        },
        leading: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF7B2FF7).withOpacity(0.2),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            Icons.chat_bubble_outline,
            color: const Color(0xFF7B2FF7),
            size: 16,
          ),
        ),
        title: Text(
          session.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withOpacity(0.9),
            fontSize: 14,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
          ).merge(GoogleFonts.fredoka()),
        ),
        subtitle: Text(
          _formatTimestamp(session.updatedAt),
          style: TextStyle(
            color: Colors.white.withOpacity(0.4),
            fontSize: 12,
          ),
        ),
        trailing: PopupMenuButton(
          color: const Color(0xFF2A2A2A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          icon: Icon(Icons.more_vert, color: Colors.white.withOpacity(0.5), size: 18),
          itemBuilder: (context) => [
            PopupMenuItem(
              child: Row(
                children: [
                  const Icon(Icons.edit, color: Colors.white, size: 16),
                  const SizedBox(width: 12),
                   Text('Rename', style: TextStyle(color: Colors.white, fontSize: 14).merge(GoogleFonts.fredoka())),
                ],
              ),
              onTap: () => Future.delayed(Duration.zero, () => _showRenameDialog(session)),
            ),
            PopupMenuItem(
              child: Row(
                children: [
                  const Icon(Icons.delete, color: Colors.red, size: 16),
                  const SizedBox(width: 12),
                   Text('Delete', style: TextStyle(color: Colors.red, fontSize: 14).merge(GoogleFonts.fredoka())),
                ],
              ),
              onTap: () async {
                final chatProvider = context.read<ChatProvider>();
                await chatProvider.deleteSession(session.id);
              },
            ),
          ],
        ),
      ),
    );
  }

  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final diff = now.difference(timestamp);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${timestamp.day}/${timestamp.month}/${timestamp.year}';
  }

  void _showRenameDialog(ChatSession session) {
    final controller = TextEditingController(text: session.title);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: Text('Rename Chat', style: const TextStyle(color: Colors.white).merge(GoogleFonts.fredoka())),
        content: TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Enter new name',
            hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)).merge(GoogleFonts.fredoka()),
            filled: true,
            fillColor: const Color(0xFF1A1A1A),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel', style: TextStyle(color: Colors.white.withOpacity(0.7)).merge(GoogleFonts.fredoka())),
          ),
          ElevatedButton(
            onPressed: () async {
              if (controller.text.trim().isNotEmpty) {
                final chatProvider = context.read<ChatProvider>();
                await chatProvider.renameSession(session.id, controller.text.trim());
                Navigator.pop(context);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF7B2FF7),
            ),
            child:  Text('Rename',style: TextStyle(color: Colors.green.withOpacity(0.7),fontWeight: FontWeight.w900).merge(GoogleFonts.fredoka())),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        border: Border(
          bottom: BorderSide(color: Colors.white.withOpacity(0.1), width: 1),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => setState(() => _sidebarVisible = !_sidebarVisible),
            icon: Icon(
              _sidebarVisible ? Icons.menu_open : Icons.menu,
              color: Colors.white.withOpacity(0.7),
            ),
          ),
          const Spacer(),
          _buildModeSelector(),
          const SizedBox(width: 8),
          _buildVoiceToggle(),
          const SizedBox(width: 8),
          _buildMenuButton(),
        ],
      ),
    );
  }

  Widget _buildModeSelector() {
    return PopupMenuButton<String>(
      color: const Color(0xFF2A2A2A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      offset: const Offset(0, 50),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withOpacity(0.1)),
        ),
        child: Row(
          children: [
            Text(
              _selectedMode,
              style: const TextStyle(color: Colors.white, fontSize: 14).merge(GoogleFonts.fredoka()),
            ),
            const SizedBox(width: 4),
            Icon(Icons.keyboard_arrow_down, color: Colors.white.withOpacity(0.7), size: 18),
          ],
        ),
      ),
      itemBuilder: (context) => ['Care', 'Fun', 'Vet', 'Business']
          .map((mode) => PopupMenuItem(
        value: mode,
        child: Text(mode, style: const TextStyle(color: Colors.white).merge(GoogleFonts.fredoka())),
      ))
          .toList(),
      onSelected: (val) => setState(() => _selectedMode = val),
    );
  }

  Widget _buildVoiceToggle() {
    return GestureDetector(
      onTap: () {
        setState(() => _voiceModeEnabled = !_voiceModeEnabled);
        if (!_voiceModeEnabled) _stopSpeaking();
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: _voiceModeEnabled ? const Color(0xFF7B2FF7).withOpacity(0.2) : const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _voiceModeEnabled ? const Color(0xFF7B2FF7) : Colors.white.withOpacity(0.1),
          ),
        ),
        child: Icon(
          _voiceModeEnabled ? Icons.volume_up : Icons.volume_off,
          color: _voiceModeEnabled ? const Color(0xFF7B2FF7) : Colors.white.withOpacity(0.7),
          size: 20,
        ),
      ),
    );
  }

  Widget _buildMenuButton() {
    return PopupMenuButton(
      color: const Color(0xFF2A2A2A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      icon: Icon(Icons.more_vert, color: Colors.white.withOpacity(0.7), size: 20),
      itemBuilder: (context) => [
        PopupMenuItem(
          child: Row(
            children: [
              const Icon(Icons.pets, color: Colors.white, size: 18),
              const SizedBox(width: 12),
              Text('Dog Profile', style: const TextStyle(color: Colors.white).merge(GoogleFonts.fredoka())),
            ],
          ),
          onTap: () {
            Future.delayed(Duration.zero, () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const DogProfileScreen()));
            });
          },
        ),
        if (_availableVoices.isNotEmpty)
          PopupMenuItem(
            child: Row(
              children: [
                const Icon(Icons.record_voice_over, color: Colors.white, size: 18),
                const SizedBox(width: 12),
                Text('Change Voice', style: const TextStyle(color: Colors.white).merge(GoogleFonts.fredoka())),
              ],
            ),
            onTap: () {
              Future.delayed(Duration.zero, () => _showVoiceSelector());
            },
          ),
        PopupMenuItem(
          child: Row(
            children: [
              const Icon(Icons.delete_outline, color: Colors.red, size: 18),
              const SizedBox(width: 12),
              const Text('Clear Chat', style: TextStyle(color: Colors.red)),
            ],
          ),
          onTap: _clearChat,
        ),
      ],
    );
  }

  void _showVoiceSelector() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: Text('Select Voice', style: const TextStyle(color: Colors.white).merge(GoogleFonts.fredoka())),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Default', style: TextStyle(color: Colors.white)),
                leading: Radio<String>(
                  value: 'default',
                  groupValue: _selectedVoice,
                  onChanged: (val) {
                    setState(() => _selectedVoice = val!);
                    Navigator.pop(context);
                  },
                  activeColor: const Color(0xFF7B2FF7),
                ),
              ),
              ..._availableVoices.map((voice) {
                final name = voice['name'] as String;
                final locale = voice['locale'] as String;
                if (locale.startsWith('en')) {
                  return ListTile(
                    title: Text(
                      name.length > 30 ? '${name.substring(0, 30)}...' : name,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                    leading: Radio<String>(
                      value: name,
                      groupValue: _selectedVoice,
                      onChanged: (val) {
                        setState(() => _selectedVoice = val!);
                        Navigator.pop(context);
                      },
                      activeColor: const Color(0xFF7B2FF7),
                    ),
                  );
                }
                return const SizedBox.shrink();
              }).toList(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF00D4FF), Color(0xFF7B2FF7)],
              ),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.pets, color: Colors.white, size: 48),
          ),
          const SizedBox(height: 24),
          Text(
            'Ask me anything about dogs!',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.5,
            ).merge(GoogleFonts.fredoka()),
          ),
          const SizedBox(height: 12),
          Text(
            'I can help with care, fun facts, health, and more',
            style: TextStyle(
              color: Colors.white.withOpacity(0.5),
              fontSize: 14,
            ).merge(GoogleFonts.fredoka()),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageList(ChatProvider chat) {
    return ListView.builder(
      reverse: true,
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: chat.messages.length,
      itemBuilder: (context, index) {
        final msg = chat.messages[chat.messages.length - 1 - index];
        final isUser = msg.sender == Sender.user;
        return _buildMessageBubble(msg, isUser);
      },
    );
  }

  Widget _buildMessageBubble(Message msg, bool isUser) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF00D4FF), Color(0xFF7B2FF7)],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.pets, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (!isUser)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'PawAI',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.7),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ).merge(GoogleFonts.fredoka()),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isUser ? const Color(0xFF2A2A2A) : const Color(0xFF1A1A1A),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isUser ? Colors.transparent : Colors.white.withOpacity(0.1),
                    ),
                  ),
                  child: Text(
                    msg.text,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: 15,
                      height: 1.5,
                      letterSpacing: -0.2,
                    ).merge(GoogleFonts.fredoka()),
                  ),
                ),
              ],
            ),
          ),
          if (isUser) const SizedBox(width: 44),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF00D4FF), Color(0xFF7B2FF7)],
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.pets, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A1A),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: Row(
              children: [
                _buildDot(0),
                const SizedBox(width: 4),
                _buildDot(200),
                const SizedBox(width: 4),
                _buildDot(400),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot(int delay) {
    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        final value = (_animationController.value * 1000 - delay) % 1000 / 1000;
        final opacity = (value < 0.5 ? value * 2 : (1 - value) * 2).clamp(0.3, 1.0);
        return Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(opacity),
            shape: BoxShape.circle,
          ),
        );
      },
    );
  }

  Widget _buildInputArea() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        border: Border(
          top: BorderSide(color: Colors.white.withOpacity(0.1), width: 1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A2A),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focusNode,
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'Ask me anything...',
                        hintStyle: TextStyle(
                          color: Colors.white.withOpacity(0.4),
                          fontSize: 15,
                        ).merge(GoogleFonts.fredoka()),
                        border: InputBorder.none,
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _listening ? Icons.mic : Icons.mic_none,
                      color: _listening ? const Color(0xFF7B2FF7) : Colors.white.withOpacity(0.7),
                    ),
                    onPressed: _listen,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF00D4FF), Color(0xFF7B2FF7)],
              ),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.arrow_upward, color: Colors.white),
              onPressed: () => _sendMessage(),
            ),
          ),
        ],
      ),
    );
  }
}

class GridPainter extends CustomPainter {
  final double animationValue;

  GridPainter(this.animationValue);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.03)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    const gridSize = 35.0;
    final offsetY = (animationValue * gridSize) % gridSize;
    final offsetX = 0.0;

    for (double x = -gridSize + offsetX; x <= size.width + gridSize; x += gridSize) {
      canvas.drawLine(
        Offset(x, -gridSize),
        Offset(x, size.height + gridSize),
        paint,
      );
    }

    for (double y = -gridSize + offsetY; y <= size.height + gridSize; y += gridSize) {
      canvas.drawLine(
        Offset(-gridSize, y),
        Offset(size.width + gridSize, y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(GridPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}