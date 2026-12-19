import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _channel = MethodChannel('teili/links');

/// A link tapped before anyone listens, such as on the welcome screen.
String? _pending;
void Function(String link)? _listener;

/// Starts taking links tapped while Teili runs. Called once from main, so
/// a link that arrives before the home screen is kept for it.
void startIncomingLinks() {
  _channel.setMethodCallHandler((call) async {
    if (call.method != 'link' || call.arguments is! String) return;
    final link = call.arguments as String;
    final listener = _listener;
    if (listener == null) {
      _pending = link;
    } else {
      listener(link);
    }
  });
}

/// Passes the invite links that open Teili to [onLink]: the one it was
/// started with, and any tapped while it runs. See MainActivity.kt.
class IncomingLinks extends StatefulWidget {
  const IncomingLinks({super.key, required this.onLink, required this.child});

  final void Function(String link) onLink;
  final Widget child;

  @override
  State<IncomingLinks> createState() => _IncomingLinksState();
}

class _IncomingLinksState extends State<IncomingLinks> {
  @override
  void initState() {
    super.initState();
    _listener = _take;
    final pending = _pending;
    _pending = null;
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _take(pending));
    }
    unawaited(_initial());
  }

  void _take(String link) {
    if (mounted) widget.onLink(link);
  }

  Future<void> _initial() async {
    try {
      final link = await _channel.invokeMethod<String>('initialLink');
      if (link != null) _take(link);
    } on MissingPluginException {
      // Not on Android, or in a test.
    } on PlatformException {
      // No link then.
    }
  }

  @override
  void dispose() {
    if (_listener == _take) _listener = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Opens the system share sheet for [text]. False where there is none.
Future<bool> shareText(String text) async {
  try {
    await _channel.invokeMethod<void>('share', {'text': text});
    return true;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}
