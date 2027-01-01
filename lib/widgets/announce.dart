// A short message for screen readers about something that has just happened.
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart' show FocusNode;

/// Says [message] politely. Unlike a live region it is said again when the
/// same thing happens twice, and needs nothing on the screen.
void nsAnnounce(String message) =>
    SemanticsService.announce(message, TextDirection.ltr);

/// Takes the focus to the first field with an error, which is then read. When
/// the focus is there already nothing new would be read, so [error] is said.
void nsFocusError(FocusNode field, String error) =>
    field.hasFocus ? nsAnnounce(error) : field.requestFocus();
