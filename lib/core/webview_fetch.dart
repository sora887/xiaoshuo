import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 全局 navigatorKey：WebView 需要挂到 Overlay 上才能真正加载并执行 JS。
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

const _ua =
    'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36';

/// Cloudflare / 人机验证拦截页的特征词（官方方案：靠关键词而不是长度判断，
/// 因为 Turnstile 页面本身就含大量内联 JS）。
const _cfMarkers = [
  'Just a moment',
  'cf-browser-verification',
  'Checking your browser',
  'cf-challenge-running',
  'managed_checking_msg',
  'cf-please-wait',
  'cf-turnstile-wrapper',
  '正在进行安全验证',
  'Attention Required! | Cloudflare',
];

bool looksLikeChallenge(String html) {
  if (html.trim().length < 200) return true;
  for (final m in _cfMarkers) {
    if (html.contains(m)) return true;
  }
  return false;
}

/// 用真实浏览器内核（WebView）抓取页面。
///
/// 纯 HTTP 请求会被 Cloudflare 5 秒盾 / JS Challenge 拦成 403，
/// 只有带 JS、Cookie、真实指纹的浏览器内核能通过。
/// 内置 3 个并行通道，避免多书源排队互相等待。
class WebViewFetcher {
  WebViewFetcher._();
  static final WebViewFetcher instance = WebViewFetcher._();

  static const _poolSize = 3;

  final List<WebViewController> _controllers = [];
  final List<OverlayEntry> _entries = [];
  final List<Future<void>> _lanes =
      List.generate(_poolSize, (_) => Future.value());
  final Map<String, bool> _domainNeedsWebView = {};
  int _next = 0;

  /// 该域名上次是否需要 WebView（命中后下次直接走 WebView，省一次失败请求）。
  bool needsWebView(String url) {
    final host = Uri.tryParse(url)?.host ?? '';
    return _domainNeedsWebView[host] == true;
  }

  void markNeedsWebView(String url, bool v) {
    final host = Uri.tryParse(url)?.host ?? '';
    if (host.isNotEmpty) _domainNeedsWebView[host] = v;
  }

  Future<WebViewController?> _acquire(int slot) async {
    final overlay = appNavigatorKey.currentState?.overlay;
    if (overlay == null) return null; // 拿不到 Overlay 就放弃，交给上层兜底
    while (_controllers.length <= slot) {
      final c = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setUserAgent(_ua);
      final e = OverlayEntry(
        builder: (_) => Positioned(
          left: 0,
          top: 0,
          width: 2,
          height: 2,
          child: Opacity(opacity: 0.02, child: WebViewWidget(controller: c)),
        ),
      );
      overlay.insert(e);
      _controllers.add(c);
      _entries.add(e);
    }
    return _controllers[slot];
  }

  /// 在指定通道上串行执行，避免同一 WebView 上 loadRequest 互相打断。
  Future<T> _onLane<T>(int lane, Future<T> Function() job) {
    final result = _lanes[lane].then((_) => job());
    _lanes[lane] = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<String?> fetch(String url,
      {Duration timeout = const Duration(seconds: 12)}) {
    final lane = _next++ % _poolSize;
    return _onLane(lane, () => _fetch(lane, url, timeout));
  }

  Future<String?> _fetch(int lane, String url, Duration timeout) async {
    try {
      final c = await _acquire(lane);
      if (c == null) return null;
      await c.loadRequest(Uri.parse(url));
      final sw = Stopwatch()..start();
      while (sw.elapsed < timeout) {
        await Future<void>.delayed(const Duration(milliseconds: 800));
        final raw = await c
            .runJavaScriptReturningResult('document.documentElement.outerHTML');
        final html = _decode(raw);
        if (html != null && !looksLikeChallenge(html)) {
          markNeedsWebView(url, true);
          return html;
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  String? _decode(dynamic raw) {
    if (raw == null) return null;
    var s = raw.toString();
    if (s.startsWith('"')) {
      try {
        final v = jsonDecode(s);
        if (v is String) s = v;
      } catch (_) {}
    }
    return s;
  }
}
