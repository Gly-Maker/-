// AI 健康助手对话页面
//
// 全屏聊天界面，支持文字输入和语音输入（长按录音），AI 回复可通过 TTS 朗读。
// 自动注入用户健康档案和近期健康数据作为 AI 上下文。
// 适老化设计：大字体（18px）、高对比度气泡、大按钮。
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/chat_message.dart';
import '../services/ai_chat_service.dart';
import '../services/ai_chat_storage.dart';
import '../services/storage_service.dart';

class AiChatPage extends StatefulWidget {
  const AiChatPage({Key? key}) : super(key: key);

  @override
  State<AiChatPage> createState() => _AiChatPageState();
}

class _AiChatPageState extends State<AiChatPage> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final AiChatService _aiService = AiChatService();
  final AiChatStorage _chatStorage = AiChatStorage();
  final StorageService _recordStorage = StorageService();

  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _flutterTts = FlutterTts();
  final Uuid _uuid = const Uuid();

  List<ChatMessage> _messages = [];
  bool _isLoading = false;
  bool _isOnline = true;
  bool _isListening = false;
  bool _autoSpeak = true;
  bool _ttsAvailable = false;
  bool _sttAvailable = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _checkConnectivity();
    _initSpeech();
    _initTts();
  }

  Future<void> _checkConnectivity() async {
    final result = await Connectivity().checkConnectivity();
    setState(() => _isOnline = !result.contains(ConnectivityResult.none));
    Connectivity().onConnectivityChanged.listen((result) {
      setState(() => _isOnline = !result.contains(ConnectivityResult.none));
    });
  }

  Future<void> _initSpeech() async {
    final available = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          setState(() => _isListening = false);
        }
      },
    );
    setState(() => _sttAvailable = available);
  }

  Future<void> _initTts() async {
    final languages = await _flutterTts.getLanguages;
    final hasZh = languages.any((lang) => lang.startsWith('zh'));
    if (hasZh) {
      await _flutterTts.setLanguage('zh-CN');
      await _flutterTts.setSpeechRate(0.45);
      await _flutterTts.setPitch(1.0);
      setState(() => _ttsAvailable = true);
    }
  }

  Future<void> _loadHistory() async {
    final messages = await _chatStorage.getMessages();
    setState(() => _messages = messages);
  }

  Future<void> _sendMessage(String text) async {
    if (text.trim().isEmpty || !_isOnline) return;

    final userMsg = ChatMessage(
      id: _uuid.v4(),
      content: text.trim(),
      role: ChatRole.user,
      timestamp: DateTime.now(),
      isVoiceInput: _isListening,
    );

    setState(() {
      _messages.insert(0, userMsg);
      _isLoading = true;
    });

    await _chatStorage.saveMessage(userMsg);
    _textController.clear();

    try {
      final systemPrompt = await _buildHealthContextPrompt();
      final history = await _chatStorage.getMessages();

      final reply = await _aiService.sendMessage(
        systemPrompt: systemPrompt,
        history: history,
        newMessage: userMsg.content,
      );

      if (reply != null && mounted) {
        final assistantMsg = ChatMessage(
          id: _uuid.v4(),
          content: reply,
          role: ChatRole.assistant,
          timestamp: DateTime.now(),
          isVoiceInput: false,
        );

        setState(() {
          _messages.insert(0, assistantMsg);
          _isLoading = false;
        });

        await _chatStorage.saveMessage(assistantMsg);

        if (_autoSpeak && _ttsAvailable) {
          await _flutterTts.speak(reply);
        }
      }
    } catch (e) {
      debugPrint('❌ [AiChatPage] 发送失败: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.toString().contains('超时') ? 'AI响应超时，请稍后重试' : 'AI服务异常，请稍后重试',
              style: const TextStyle(fontSize: 18),
            ),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<String> _buildHealthContextPrompt() async {
    final prefs = await SharedPreferences.getInstance();
    final age = int.tryParse(prefs.getString('profile_age') ?? '') ?? 0;
    final gender = prefs.getString('profile_gender') ?? '';
    final heightStr = prefs.getString('profile_height');
    final height = double.tryParse(heightStr ?? '');
    final diseasesStr = prefs.getString('profile_diseases') ?? '';
    final diseases = diseasesStr.isNotEmpty ? diseasesStr.split(',').toList() : <String>[];
    final dietPreference = prefs.getString('profile_dietPreference');

    String summary = '';
    try {
      final now = DateTime.now();
      final weekAgo = now.subtract(const Duration(days: 7));
      final records = await _recordStorage.getRecordsInRange(start: weekAgo, end: now);

      if (records.isNotEmpty) {
        final bpRecords = records.where((r) => r.type == 'bp').toList();
        final bsRecords = records.where((r) => r.type == 'bs').toList();
        final weightRecords = records.where((r) => r.type == 'weight').toList();

        final parts = <String>[];
        if (bpRecords.isNotEmpty) {
          final sbpAvg = bpRecords.map((r) => r.value1).reduce((a, b) => a + b) / bpRecords.length;
          parts.add('近7天血压记录${bpRecords.length}次，平均收缩压${sbpAvg.toStringAsFixed(0)}mmHg');
        }
        if (bsRecords.isNotEmpty) {
          final bsAvg = bsRecords.map((r) => r.value1).reduce((a, b) => a + b) / bsRecords.length;
          parts.add('血糖记录${bsRecords.length}次，平均${bsAvg.toStringAsFixed(1)}mmol/L');
        }
        if (weightRecords.isNotEmpty) {
          final wAvg = weightRecords.map((r) => r.value1).reduce((a, b) => a + b) / weightRecords.length;
          parts.add('体重记录${weightRecords.length}次，平均${wAvg.toStringAsFixed(1)}kg');
        }

        if (parts.isNotEmpty) {
          summary = '用户近7天健康数据：${parts.join('；')}。';
        }
      }
    } catch (e) {
      debugPrint('⚠️ [AiChatPage] 构建健康摘要失败: $e');
    }

    return _aiService.buildSystemPrompt(
      age: age,
      gender: gender == 'female' ? '女' : gender == 'male' ? '男' : '',
      diseases: diseases,
      height: height,
      dietPreference: dietPreference,
      recentRecordsSummary: summary,
    );
  }

  void _startListening() async {
    if (!_sttAvailable || _isLoading) return;

    setState(() => _isListening = true);
    try {
      await _speech.listen(
        onResult: (result) {
          _textController.text = result.recognizedWords;
        },
        listenOptions: stt.SpeechListenOptions(
          localeId: 'zh_CN',
        ),
      );
    } catch (e) {
      setState(() => _isListening = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('未识别到语音，请再说一次', style: TextStyle(fontSize: 18)),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _stopListening() {
    _speech.stop();
    setState(() => _isListening = false);
  }

  Future<void> _speakMessage(ChatMessage message) async {
    if (_ttsAvailable) {
      await _flutterTts.speak(message.content);
    }
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空对话', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        content: const Text('确定要清空所有对话记录吗？', style: TextStyle(fontSize: 18)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消', style: TextStyle(fontSize: 18)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确定', style: TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _chatStorage.clearHistory();
      setState(() => _messages = []);
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    _flutterTts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('AI健康助手', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            if (!_isOnline)
              const Text(' (离线)', style: TextStyle(fontSize: 16, color: Colors.orange)),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(_autoSpeak ? Icons.volume_up : Icons.volume_off, size: 28),
            tooltip: _autoSpeak ? '关闭自动播报' : '开启自动播报',
            onPressed: () => setState(() => _autoSpeak = !_autoSpeak),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 28),
            tooltip: '清空对话',
            onPressed: _messages.isNotEmpty ? _clearHistory : null,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty ? _buildEmptyState() : _buildMessageList(),
          ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 12),
                  Text('AI正在思考...', style: TextStyle(fontSize: 16, color: Colors.grey)),
                ],
              ),
            ),
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.chat_bubble_outline, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            _isOnline ? '有什么健康问题想问我？' : '当前无网络连接',
            style: TextStyle(fontSize: 20, color: Colors.grey[400]),
          ),
          const SizedBox(height: 8),
          Text(
            _isOnline ? '您可以打字或按住麦克风说话' : 'AI助手需要联网使用',
            style: TextStyle(fontSize: 16, color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageList() {
    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      padding: const EdgeInsets.all(16),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final msg = _messages[index];
        return _buildBubble(msg);
      },
    );
  }

  Widget _buildBubble(ChatMessage msg) {
    final isUser = msg.isUser;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            const CircleAvatar(
              backgroundColor: Colors.blue,
              radius: 18,
              child: Icon(Icons.health_and_safety, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isUser ? Colors.blue : Colors.grey[100],
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: isUser ? const Radius.circular(16) : Radius.zero,
                  bottomRight: isUser ? Radius.zero : const Radius.circular(16),
                ),
              ),
              child: Column(
                crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  Text(
                    msg.content,
                    style: TextStyle(
                      fontSize: 18,
                      color: isUser ? Colors.white : Colors.black87,
                    ),
                  ),
                  if (!isUser && _ttsAvailable)
                    GestureDetector(
                      onTap: () => _speakMessage(msg),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Icon(Icons.volume_up, size: 20, color: Colors.grey[400]),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (isUser) const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4, offset: const Offset(0, -1))],
      ),
      child: SafeArea(
        child: Row(
          children: [
            GestureDetector(
              onTapDown: _isOnline ? (_) => _startListening() : null,
              onTapUp: _isOnline ? (_) => _stopListening() : null,
              onTapCancel: _isOnline ? () => _stopListening() : null,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _isListening
                      ? Colors.red
                      : (_isOnline ? Colors.blue.withValues(alpha: 0.1) : Colors.grey[100]),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Icon(
                  _isListening ? Icons.mic : Icons.mic_none,
                  color: _isListening ? Colors.white : (_isOnline ? Colors.blue : Colors.grey),
                  size: 28,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _textController,
                enabled: _isOnline,
                style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(
                  hintText: _isOnline ? '输入您的问题...' : '网络不可用，AI助手需要联网',
                  hintStyle: TextStyle(fontSize: 18, color: Colors.grey[400]),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: _isOnline ? Colors.grey[100] : Colors.grey[50],
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                ),
                onSubmitted: _sendMessage,
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: _isOnline ? () => _sendMessage(_textController.text) : null,
              icon: Icon(
                Icons.send_rounded,
                size: 28,
                color: _isOnline ? Colors.blue : Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }
}