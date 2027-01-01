// A short message for screen readers about something that has just happened.
import 'package:flutter/semantics.dart';

/// Says [message] politely. Unlike a live region it is said again when the
/// same thing happens twice, and needs nothing on the screen.
void nsAnnounce(String message) =>
    SemanticsService.announce(message, TextDirection.ltr);
