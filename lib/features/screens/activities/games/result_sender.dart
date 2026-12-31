// Sending the result of one finished game.
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../../models/activity_models.dart';
import '../../../../services/api_service.dart';
import '../../../../services/session_manager.dart';
import '../../../../widgets/toast.dart';

enum SendState { sending, sent, failed }

const resultFailedMessage = 'No s’han pogut enviar els resultats.';

/// Sends one result, once, from the moment it is made; [retry] repeats a failed
/// send with the same values. No page owns it, so leaving the page leaves the
/// request running. It never outlives the session it was made in: after the
/// first change it starts no further request and shows no toast.
class ResultSender extends ValueNotifier<SendState> {
  /// [id] is looked up by [title] when not given. [sentMessage] is the toast
  /// for a success nobody is watching.
  ResultSender({
    required this.title,
    String? id,
    required this.score,
    required this.seconds,
    this.sentMessage,
  })  : _id = id,
        _kind = SessionManager.kind.value,
        _email = SessionManager.profile.value?['email'],
        _account = _tokenSubject(),
        super(SendState.sending) {
    _run();
  }

  final String title;
  final double score, seconds;
  final String? sentMessage;
  String? _id;

  // Whose result this is. The kind alone does not tell: signing in as a second
  // patient leaves it as it was.
  final SessionKind _kind;
  final Object? _email;
  final Future<String?> _account;
  bool _over = false;

  /// Says whether the player still looks at the result. Without it, or when it
  /// says no, the outcome is told by a toast.
  bool Function()? onScreen;

  Future<void> retry() async {
    if (value != SendState.failed) return;
    value = SendState.sending;
    await _run();
  }

  void _end() => _over = true;

  Future<bool> _sameSession() async {
    final account = await _account;
    final current = await _tokenSubject();
    if (SessionManager.kind.value != _kind ||
        SessionManager.profile.value?['email'] != _email ||
        current != account) {
      _end();
    }
    return !_over;
  }

  // The account a token belongs to. It stays when the token is refreshed, and
  // changes before the new profile is saved. Null for the demo's token.
  static Future<String?> _tokenSubject() async {
    try {
      final token = await SessionManager.getToken();
      final payload = base64Url.normalize(token!.split('.')[1]);
      final claims = json.decode(utf8.decode(base64Url.decode(payload)));
      return (claims as Map)['sub']?.toString();
    } catch (_) {
      return null;
    }
  }

  Future<void> _run() async {
    var ok = false;
    SessionManager.kind.addListener(_end);
    try {
      if (await _sameSession()) {
        _id ??= (await ApiService.getActivity(title)).id;
        // Asked again: the completion is a second request.
        if (await _sameSession()) {
          await ApiService.completeActivity(ActivityCompleteRequest(
              id: _id!, score: score, secondsToFinish: seconds));
          ok = true;
        }
      }
    } catch (e) {
      debugPrint('Result of $title not sent: $e');
    }
    final same = await _sameSession();
    SessionManager.kind.removeListener(_end);
    if (same && !(onScreen?.call() ?? false)) {
      final message = ok ? sentMessage : resultFailedMessage;
      if (message != null) showNsToast(message);
    }
    value = ok ? SendState.sent : SendState.failed;
  }
}
