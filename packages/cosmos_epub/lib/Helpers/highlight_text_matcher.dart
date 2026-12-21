/// Matches selected text against the original text while accounting for
/// visible hyphens inserted at automatic line breaks.
class HighlightTextMatcher {
  /// Returns the matching range in [sourceText], using UTF-16 offsets.
  ///
  /// A hyphen in the selection is ignored only when the source has no hyphen
  /// at that position and the following character matches the source.
  /// Real hyphens present in the source are preserved.
  static (int, int)? findRange(
    String selectedText,
    String sourceText, {
    int? preferredStart,
    int? preferredEnd,
  }) {
    final selected = _normalize(selectedText);
    final source = _normalize(sourceText);

    if (selected.text.isEmpty || source.text.isEmpty) return null;

    (int, int)? firstMatch;

    for (var start = 0; start < source.text.length; start++) {
      var selectedIndex = 0;
      var sourceIndex = start;
      var matched = true;

      while (selectedIndex < selected.text.length) {
        if (sourceIndex >= source.text.length) {
          matched = false;
          break;
        }

        final selectedChar = selected.text[selectedIndex];
        final sourceChar = source.text[sourceIndex];

        if (selectedChar == sourceChar) {
          selectedIndex++;
          sourceIndex++;
          continue;
        }

        // A visible hyphen may have been generated from a soft hyphen.
        // Ignore it only if the next selected character matches the source.
        if (selectedChar == '-' &&
            selectedIndex + 1 < selected.text.length &&
            selected.text[selectedIndex + 1] == sourceChar &&
            sourceIndex > start &&
            !_isWhitespace(sourceChar)) {
          selectedIndex++;
          continue;
        }

        matched = false;
        break;
      }

      if (matched) {
        final originalStart = source.offsets[start];
        final originalEnd = source.offsets[sourceIndex - 1] + 1;
        final candidate = (originalStart, originalEnd);

        firstMatch ??= candidate;

        final hasPreferredRange = preferredStart != null &&
            preferredEnd != null &&
            preferredEnd > preferredStart;

        if (hasPreferredRange &&
            originalStart >= preferredStart &&
            originalEnd <= preferredEnd) {
          return candidate;
        }
      }
    }

    return firstMatch;
  }

  /// Returns true when two half-open ranges intersect.
  static bool rangesOverlap(
    int firstStart,
    int firstEnd,
    int secondStart,
    int secondEnd,
  ) {
    return firstStart < secondEnd && secondStart < firstEnd;
  }

  static ({String text, List<int> offsets}) _normalize(String value) {
    final units = value.codeUnits;
    final buffer = StringBuffer();
    final offsets = <int>[];
    int? pendingWhitespace;

    for (var i = 0; i < units.length; i++) {
      final unit = units[i];

      // Soft hyphens do not occupy a position in the reference text.
      if (unit == 0x00AD) continue;

      // Remove a line-break hyphen, but preserve ordinary hyphens.
      if (unit == 0x2D &&
          i + 1 < units.length &&
          (units[i + 1] == 0x0A || units[i + 1] == 0x0D)) {
        if (units[i + 1] == 0x0D &&
            i + 2 < units.length &&
            units[i + 2] == 0x0A) {
          i += 2;
        } else {
          i++;
        }
        continue;
      }

      final character = String.fromCharCode(unit);

      if (_isWhitespace(character)) {
        pendingWhitespace ??= i;
        continue;
      }

      if (pendingWhitespace != null && offsets.isNotEmpty) {
        buffer.write(' ');
        offsets.add(pendingWhitespace);
      }
      pendingWhitespace = null;

      buffer.write(character);
      offsets.add(i);
    }

    return (text: buffer.toString(), offsets: offsets);
  }

  static bool _isWhitespace(String value) {
    return RegExp(r'[\s\u00A0\u202F]').hasMatch(value);
  }
}
