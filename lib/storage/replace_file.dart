import 'dart:io';

/// Moves [tmp] over the file at [path]. On Windows that can fail for a
/// moment while a virus scanner or the indexer still has the new file open,
/// so it is tried a few times there with a short pause.
Future<void> replaceFile(File tmp, String path) async {
  for (var attempt = 1; ; attempt++) {
    try {
      await tmp.rename(path);
      return;
    } on FileSystemException {
      if (!Platform.isWindows || attempt >= 5) rethrow;
      await Future<void>.delayed(Duration(milliseconds: 20 * attempt));
    }
  }
}
