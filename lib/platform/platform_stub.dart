import 'dart:io';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Only a browser has this preference; elsewhere MediaQuery tells it.
bool get reducedMotion => false;

/// Returns the function that stops listening.
void Function() onReducedMotionChange(void Function() callback) => () {};

void setHtmlLang(String lang) {}

void setHtmlCalm(bool calm) {}

/// Only a browser would follow a link of the semantics tree by itself.
void keepSemanticLinksInApp() {}

String? sessionGet(String key) => null;

void sessionSet(String key, String? value) {}

/// Where [saveFile] and the recorder put their files; a test sets its own.
Future<Directory> Function() tempFolder = getTemporaryDirectory;

/// Removes the reports and the voice pieces left in that folder.
Future<void> deleteTempFiles() async {
  try {
    final left = RegExp(r'^(informe_.*\.pdf|chunk_\d+\.webm)$');
    await for (final file in (await tempFolder()).list()) {
      if (file is File && left.hasMatch(file.uri.pathSegments.last)) {
        await file.delete();
      }
    }
  } catch (_) {
    // No folder, or a file that will not go: the next start tries again.
  }
}

/// Writes the file to the temporary folder and opens it.
Future<void> saveFile(String name, Uint8List bytes, String mime) async {
  final file = File('${(await tempFolder()).path}/$name');
  await file.writeAsBytes(bytes);
  final result = await OpenFilex.open(file.path, type: mime);
  if (result.type != ResultType.done) throw Exception(result.message);
}
