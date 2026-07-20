import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

class CtechPayCardWebViewResult {
  const CtechPayCardWebViewResult({
    required this.url,
    required this.cancelled,
    this.failed = false,
  });

  final String url;
  final bool cancelled;
  final bool failed;
}

class CtechPayCardWebViewPage extends StatefulWidget {
  const CtechPayCardWebViewPage({
    super.key,
    required this.initialUrl,
    required this.successUrl,
    required this.cancelUrl,
    this.title = 'Card Checkout',
  });

  final String initialUrl;
  final String successUrl;
  final String cancelUrl;
  final String title;

  @override
  State<CtechPayCardWebViewPage> createState() =>
      _CtechPayCardWebViewPageState();
}

class _CtechPayCardWebViewPageState extends State<CtechPayCardWebViewPage> {
  late final WebViewController _controller;
  var _progress = 0;

  @override
  void initState() {
    super.initState();

    _ensureWebViewPlatform();

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (progress) {
            if (mounted) {
              setState(() => _progress = progress);
            }
          },
          onNavigationRequest: (request) {
            final url = request.url;
            final returnState = _returnState(url);
            if (returnState != null) {
              Navigator.of(context).pop(
                CtechPayCardWebViewResult(
                  url: url,
                  cancelled: returnState == _HostedReturnState.cancelled,
                  failed: returnState == _HostedReturnState.failed,
                ),
              );
              return NavigationDecision.prevent;
            }

            if (_matches(url, widget.successUrl)) {
              Navigator.of(context).pop(
                CtechPayCardWebViewResult(url: url, cancelled: false),
              );
              return NavigationDecision.prevent;
            }

            if (_matches(url, widget.cancelUrl)) {
              Navigator.of(context).pop(
                CtechPayCardWebViewResult(url: url, cancelled: true),
              );
              return NavigationDecision.prevent;
            }

            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.initialUrl));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        leading: IconButton(
          tooltip: 'Close checkout',
          icon: const Icon(Icons.close),
          onPressed: () {
            Navigator.of(context).pop(
              CtechPayCardWebViewResult(
                  url: widget.initialUrl, cancelled: true),
            );
          },
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_progress < 100) LinearProgressIndicator(value: _progress / 100),
        ],
      ),
    );
  }

  bool _matches(String currentUrl, String targetUrl) {
    final current = Uri.tryParse(currentUrl);
    final target = Uri.tryParse(targetUrl);
    if (current == null || target == null) {
      return currentUrl.startsWith(targetUrl);
    }

    return current.scheme == target.scheme &&
        current.host == target.host &&
        _normalizePath(current.path) == _normalizePath(target.path);
  }

  _HostedReturnState? _returnState(String url) {
    final uri = Uri.tryParse(url);
    final text = [
      url,
      if (uri != null) uri.path,
      if (uri != null) uri.query,
      if (uri != null) uri.fragment,
    ].join(' ').toLowerCase();

    if (text.contains('failed') ||
        text.contains('failure') ||
        text.contains('unsuccessful') ||
        text.contains('notsuccessful') ||
        text.contains('declined') ||
        text.contains('rejected') ||
        text.contains('aborted') ||
        text.contains('error')) {
      return _HostedReturnState.failed;
    }

    if (text.contains('cancel') ||
        text.contains('cancelled') ||
        text.contains('canceled') ||
        text.contains('basket')) {
      return _HostedReturnState.cancelled;
    }

    return null;
  }

  String _normalizePath(String path) {
    if (path.length > 1 && path.endsWith('/')) {
      return path.substring(0, path.length - 1);
    }

    return path;
  }

  void _ensureWebViewPlatform() {
    if (WebViewPlatform.instance != null) {
      return;
    }

    if (Platform.isAndroid) {
      WebViewPlatform.instance = AndroidWebViewPlatform();
      return;
    }

    if (Platform.isIOS || Platform.isMacOS) {
      WebViewPlatform.instance = WebKitWebViewPlatform();
    }
  }
}

enum _HostedReturnState { cancelled, failed }
