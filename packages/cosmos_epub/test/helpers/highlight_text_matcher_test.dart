import 'package:flutter_test/flutter_test.dart';
import 'package:cosmos_epub/Helpers/highlight_text_matcher.dart';

void main() {
  group('HighlightTextMatcher.findRange', () {
    test('matches a word split by a visible line-break hyphen', () {
      const source = 'Un accident est survenu.';
      const selected = 'acci-dent';

      final range = HighlightTextMatcher.findRange(selected, source);

      expect(range, isNotNull);
      expect(source.substring(range!.$1, range.$2), 'accident');
    });

    test('matches a longer selection containing a split word', () {
      const source =
          'ce qui signifiait que l’unique membre d’équipage avait réussi '
          'à abandonner son vaisseau avant la phase de pulvérisation.';
      const selected =
          'ce qui sig-nifiait que l’unique membre d’équipage avait réussi '
          'à abandonner son vaisseau avant la phase de pulvéri-sation.';

      final range = HighlightTextMatcher.findRange(selected, source);

      expect(range, isNotNull);
      expect(source.substring(range!.$1, range.$2), source);
    });

    test('matches soft hyphens without adding them to the range', () {
      const source = 'acci\u00ADdent';
      const selected = 'accident';

      final range = HighlightTextMatcher.findRange(selected, source);

      expect(range, (0, source.length));
    });

    test('matches a hyphen followed by a line break', () {
      const source = 'acci-\ndent';
      const selected = 'accident';

      final range = HighlightTextMatcher.findRange(selected, source);

      expect(range, isNotNull);
      expect(source.substring(range!.$1, range.$2), source);
    });

    test('preserves real hyphens in compound words', () {
      const source = 'un arc-en-ciel magnifique';
      const selected = 'arc-en-ciel';

      final range = HighlightTextMatcher.findRange(selected, source);

      expect(range, isNotNull);
      expect(source.substring(range!.$1, range.$2), 'arc-en-ciel');
    });

    test('does not match a compound word when its real hyphens are missing',
        () {
      const source = 'un arc-en-ciel magnifique';
      const selected = 'arcenciel';

      expect(
        HighlightTextMatcher.findRange(selected, source),
        isNull,
      );
    });

    test('normalizes repeated spaces and non-breaking spaces', () {
      const source = 'un texte avec plusieurs espaces';
      const selected = 'texte  avec\u00A0plusieurs';

      final range = HighlightTextMatcher.findRange(selected, source);

      expect(range, isNotNull);
      expect(source.substring(range!.$1, range.$2), 'texte avec plusieurs');
    });

    test('returns the correct offsets when text occurs more than once', () {
      const source = 'accident puis un autre accident';
      const selected = 'accident';

      final range = HighlightTextMatcher.findRange(selected, source);

      expect(range, (0, 8));
    });

    test('prefers the occurrence inside the tapped paragraph', () {
      const source = 'accident dans le premier paragraphe. '
          'accident dans le second paragraphe.';
      const selected = 'accident';

      final secondStart = source.indexOf(
        selected,
        source.indexOf(selected) + selected.length,
      );

      final range = HighlightTextMatcher.findRange(
        selected,
        source,
        preferredStart: secondStart,
        preferredEnd: source.length,
      );

      expect(range, (secondStart, secondStart + selected.length));
    });

    test('falls back to the first occurrence outside the tapped paragraph', () {
      const source = 'accident dans le premier paragraphe. '
          'accident dans le second paragraphe.';
      const selected = 'accident';

      final range = HighlightTextMatcher.findRange(
        selected,
        source,
        preferredStart: source.length - 5,
        preferredEnd: source.length,
      );

      expect(range, (0, selected.length));
    });

    test('returns null when the selection is not in the source', () {
      expect(
        HighlightTextMatcher.findRange('texte absent', 'texte présent'),
        isNull,
      );
    });
  });

  group('HighlightTextMatcher.rangesOverlap', () {
    test('recognizes a selection inside an existing highlight', () {
      expect(
        HighlightTextMatcher.rangesOverlap(10, 30, 15, 20),
        isTrue,
      );
    });

    test('recognizes a selection covering an existing highlight', () {
      expect(
        HighlightTextMatcher.rangesOverlap(10, 30, 5, 35),
        isTrue,
      );
    });

    test('does not match adjacent ranges', () {
      expect(
        HighlightTextMatcher.rangesOverlap(10, 20, 20, 30),
        isFalse,
      );
    });
  });
}
