import 'dart:convert';

class WordEntry {
  WordEntry({
    required this.id,
    required this.original,
    required this.translation,
    this.reading = '',
    this.note = '',
  });
  final String id, original, translation, reading, note;
  factory WordEntry.fromJson(Map<String, dynamic> j) => WordEntry(
    id: j['id'] as String,
    original: j['original'] as String,
    translation: j['translation'] as String,
    reading: j['reading'] as String? ?? '',
    note: j['note'] as String? ?? '',
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'original': original,
    'translation': translation,
    'reading': reading,
    'note': note,
  };
}

class WordList {
  WordList({
    required this.id,
    required this.name,
    required this.from,
    required this.to,
    List<WordEntry>? words,
  }) : words = words ?? [];
  final String id, from, to;
  String name;
  final List<WordEntry> words;
  factory WordList.fromJson(Map<String, dynamic> j) => WordList(
    id: j['id'] as String,
    name: j['name'] as String,
    from: j['from'] as String,
    to: j['to'] as String,
    words: (j['words'] as List)
        .map((v) => WordEntry.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList(),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'from': from,
    'to': to,
    'words': words.map((w) => w.toJson()).toList(),
  };
}

class ChatEntry {
  ChatEntry({
    required this.id,
    required this.role,
    required this.text,
    this.finalText = '',
    this.interim = false,
    this.translation = '',
    this.reading = '',
    this.refinementSource = '',
  });
  final String id, role;
  String text, finalText, translation, reading, refinementSource;
  bool interim;
  factory ChatEntry.fromJson(Map<String, dynamic> j) => ChatEntry(
    id: j['id'] as String,
    role: j['role'] as String,
    text: j['text'] as String,
    translation: j['translation'] as String? ?? '',
    reading: j['reading'] as String? ?? '',
    refinementSource: j['refinementSource'] as String? ?? '',
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'role': role,
    'text': text,
    'translation': translation,
    'reading': reading,
    'refinementSource': refinementSource,
  };
}

class SavedChat {
  SavedChat({
    required this.id,
    required this.createdAt,
    required this.from,
    required this.to,
    List<ChatEntry>? messages,
  }) : messages = messages ?? [];
  final String id, from, to;
  final DateTime createdAt;
  final List<ChatEntry> messages;
  factory SavedChat.fromJson(Map<String, dynamic> j) => SavedChat(
    id: j['id'] as String,
    createdAt: DateTime.parse(j['createdAt'] as String),
    from: j['from'] as String,
    to: j['to'] as String,
    messages: (j['messages'] as List)
        .map((v) => ChatEntry.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList(),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'createdAt': createdAt.toIso8601String(),
    'from': from,
    'to': to,
    'messages': messages.map((m) => m.toJson()).toList(),
  };
  SavedChat snapshot() => SavedChat(
    id: id,
    createdAt: createdAt,
    from: from,
    to: to,
    messages: [
      for (final m in messages)
        if ((m.interim ? m.finalText : m.text).trim().isNotEmpty)
          ChatEntry(
            id: m.id,
            role: m.role,
            text: m.interim ? m.finalText : m.text,
            translation: m.interim ? '' : m.translation,
            reading: m.interim ? '' : m.reading,
            refinementSource: m.refinementSource == 'pending'
                ? 'fallback'
                : m.refinementSource,
          ),
    ],
  );
}

class LocalData {
  LocalData({
    List<WordList>? lists,
    List<SavedChat>? chats,
    this.remember = false,
  }) : lists = lists ?? [],
       chats = chats ?? [];
  final List<WordList> lists;
  final List<SavedChat> chats;
  bool remember;
  static LocalData decode(String? raw) {
    if (raw == null) return LocalData();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return LocalData(
        remember: j['remember'] == true,
        lists: (j['lists'] as List)
            .map((e) => WordList.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        chats: (j['chats'] as List)
            .map((e) => SavedChat.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
    } catch (_) {
      return LocalData();
    }
  }

  String encode() => jsonEncode({
    'lists': lists.map((l) => l.toJson()).toList(),
    'chats': chats.map((c) => c.toJson()).toList(),
    'remember': remember,
  });
  bool saveChat(SavedChat source) {
    final snap = source.snapshot();
    if (snap.messages.isEmpty) return false;
    chats.removeWhere((c) => c.id == snap.id);
    chats.insert(0, snap);
    return true;
  }

  String? lookup(String from, String to, String text) {
    final key = text.trim().toLowerCase();
    for (final l in lists) {
      final forward = l.from == from && l.to == to,
          reverse = l.to == from && l.from == to;
      if (!forward && !reverse) continue;
      for (final w in l.words) {
        if ((forward ? w.original : w.translation).trim().toLowerCase() == key)
          return forward ? w.translation : w.original;
      }
    }
    return null;
  }
}

int _seq = 0;
String localId() => '${DateTime.now().microsecondsSinceEpoch}-${_seq++}';
