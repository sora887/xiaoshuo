import 'dart:convert';

/// 搜索结果（书源返回的书籍条目）。
class SearchResult {
  final String sourceId;
  final String bookId; // 书源内唯一标识
  final String title;
  final String author;
  final String? cover;
  final String? intro;
  final String? extra; // 状态/字数/最近更新等
  const SearchResult({
    required this.sourceId,
    required this.bookId,
    required this.title,
    required this.author,
    this.cover,
    this.intro,
    this.extra,
  });

  Map<String, dynamic> toJson() => {
        'sourceId': sourceId,
        'bookId': bookId,
        'title': title,
        'author': author,
        'cover': cover,
        'intro': intro,
        'extra': extra,
      };

  factory SearchResult.fromJson(Map<String, dynamic> j) => SearchResult(
        sourceId: j['sourceId'] as String,
        bookId: j['bookId'] as String,
        title: j['title'] as String? ?? '',
        author: j['author'] as String? ?? '',
        cover: j['cover'] as String?,
        intro: j['intro'] as String?,
        extra: j['extra'] as String?,
      );
}

/// 章节。
class Chapter {
  final String id; // 书源内章节标识（url 或 id）
  final String title;
  final int index;
  const Chapter({required this.id, required this.title, required this.index});

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'index': index};
  factory Chapter.fromJson(Map<String, dynamic> j) => Chapter(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        index: (j['index'] as num?)?.toInt() ?? 0,
      );
}

/// 书架中的一本书（既可以是书源书，也可以是本地书）。
class BookMeta {
  final String id; // 全局唯一：sourceId|bookId 或 local|path
  final String sourceId;
  final String bookId; // 书源内 id；本地书为文件名
  final String title;
  final String author;
  final String? cover;
  final String? intro;
  final bool isLocal;
  final String? localPath; // 本地文件绝对路径
  final String? localBookDir; // 解析后的本地书籍目录（含 chapters.json）
  final List<Chapter> chapters;
  final double progress; // 0..1
  final int chapterIndex; // 当前章节
  final String? sourceName; // 缓存来源名，方便离线显示

  const BookMeta({
    required this.id,
    required this.sourceId,
    required this.bookId,
    required this.title,
    required this.author,
    this.cover,
    this.intro,
    this.isLocal = false,
    this.localPath,
    this.localBookDir,
    this.chapters = const [],
    this.progress = 0,
    this.chapterIndex = 0,
    this.sourceName,
  });

  BookMeta copyWith({
    String? cover,
    String? intro,
    List<Chapter>? chapters,
    double? progress,
    int? chapterIndex,
    String? sourceName,
  }) =>
      BookMeta(
        id: id,
        sourceId: sourceId,
        bookId: bookId,
        title: title,
        author: author,
        cover: cover ?? this.cover,
        intro: intro ?? this.intro,
        isLocal: isLocal,
        localPath: localPath,
        localBookDir: localBookDir,
        chapters: chapters ?? this.chapters,
        progress: progress ?? this.progress,
        chapterIndex: chapterIndex ?? this.chapterIndex,
        sourceName: sourceName ?? this.sourceName,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'sourceId': sourceId,
        'bookId': bookId,
        'title': title,
        'author': author,
        'cover': cover,
        'intro': intro,
        'isLocal': isLocal,
        'localPath': localPath,
        'localBookDir': localBookDir,
        'chapters': chapters.map((c) => c.toJson()).toList(),
        'progress': progress,
        'chapterIndex': chapterIndex,
        'sourceName': sourceName,
      };

  factory BookMeta.fromJson(Map<String, dynamic> j) => BookMeta(
        id: j['id'] as String,
        sourceId: j['sourceId'] as String? ?? '',
        bookId: j['bookId'] as String? ?? '',
        title: j['title'] as String? ?? '',
        author: j['author'] as String? ?? '',
        cover: j['cover'] as String?,
        intro: j['intro'] as String?,
        isLocal: j['isLocal'] as bool? ?? false,
        localPath: j['localPath'] as String?,
        localBookDir: j['localBookDir'] as String?,
        chapters: (j['chapters'] as List?)
                ?.map((c) => Chapter.fromJson(c as Map<String, dynamic>))
                .toList() ??
            const [],
        progress: (j['progress'] as num?)?.toDouble() ?? 0,
        chapterIndex: (j['chapterIndex'] as num?)?.toInt() ?? 0,
        sourceName: j['sourceName'] as String?,
      );

  String encode() => jsonEncode(toJson());
  static BookMeta decode(String s) =>
      BookMeta.fromJson(jsonDecode(s) as Map<String, dynamic>);
}
