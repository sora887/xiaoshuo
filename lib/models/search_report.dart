import 'book.dart';

enum SearchStatus { loading, success, error, skipped, unavailable }

/// 单个书源的搜索进度与结果。搜索页按源实时展示，不再等全部源结束后才刷新。
class SearchUpdate {
  final String sourceId;
  final String sourceName;
  final SearchStatus status;
  final List<SearchResult> results;
  final String? error;
  final Duration elapsed;

  const SearchUpdate({
    required this.sourceId,
    required this.sourceName,
    required this.status,
    this.results = const [],
    this.error,
    this.elapsed = Duration.zero,
  });

  bool get isLocal => sourceId == 'local';
}
