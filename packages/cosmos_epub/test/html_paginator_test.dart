import 'package:flutter_test/flutter_test.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:cosmos_epub/Helpers/html_paginator.dart';

void main() {
  group('HtmlPaginator', () {
    late HtmlPaginator paginator;

    setUp(() {
      paginator = HtmlPaginator(
        pageWidth: 180,
        pageHeight: 160,
        fontSize: 16,
        fontFamily: 'Roboto',
      );
    });

    test('keeps a short chapter on one page', () {
      final pages = paginator.paginate(
        '<p>Un court chapitre qui tient sur une seule page.</p>',
      );

      expect(pages, hasLength(1));
      expect(pages.first, contains('Un court chapitre'));
    });

    test('splits a paragraph that is taller than one page', () {
      final text = List.filled(
        120,
        'contenu du paragraphe suffisamment long pour occuper plusieurs lignes',
      ).join(' ');

      final pages = paginator.paginate(
        '<p>DEBUT $text FIN</p>',
      );

      expect(pages.length, greaterThan(1));
      expect(pages.join(), contains('DEBUT'));
      expect(pages.join(), contains('FIN'));
    });

    test('paginates paragraphs inside nested containers', () {
      final paragraphs = List.generate(
        12,
        (index) => '<p>Paragraphe numéro $index. '
            '${List.filled(12, 'Texte de lecture.').join(' ')}</p>',
      ).join();

      final pages = paginator.paginate(
        '<html><body><section><div>$paragraphs</div></section></body></html>',
      );

      expect(pages.length, greaterThan(1));

      for (var index = 0; index < 12; index++) {
        expect(pages.join(), contains('Paragraphe numéro $index'));
      }
    });
    test('preserves inline formatting when splitting a long paragraph', () {
      final text = List.filled(
        120,
        'texte suffisamment long pour occuper plusieurs lignes',
      ).join(' ');

      final pages = paginator.paginate(
        '<p>DEBUT <strong>GRAS</strong> '
        '<em>ITALIQUE</em> <a href="https://example.com">LIEN</a> '
        '$text FIN</p>',
      );

      expect(pages.length, greaterThan(1));
      final combined = pages.join();

      expect(combined, contains('<strong>GRAS</strong>'));
      expect(combined, contains('<em>ITALIQUE</em>'));
      expect(combined, contains('href="https://example.com"'));
      expect(combined, contains('LIEN'));
      expect(combined, contains('DEBUT'));
      expect(combined, contains('FIN'));
    });

    test('preserves the exact text when splitting a paragraph', () {
      final text = List.filled(
        120,
        'contenu avec plusieurs mots et des espaces',
      ).join(' ');
      final source = '<p>DEBUT $text FIN</p>';

      final pages = paginator.paginate(source);
      final originalText = html_parser.parse(source).body!.text;
      final paginatedText = pages
          .map((page) => html_parser.parse(page).body!.text)
          .join();

      expect(pages.length, greaterThan(1));
      expect(paginatedText, originalText);
    });


    test('collapses formatting whitespace in paragraphs', () {
      final pages = paginator.paginate(
        '<p>Première ligne\n    deuxième\t\tligne</p>',
      );

      final text = pages
          .map((page) => html_parser.parse(page).body!.text)
          .join();

      expect(text, contains('Première ligne deuxième ligne'));
      expect(text, isNot(contains('\n')));
      expect(text, isNot(contains('\t')));
    });

    test('preserves whitespace inside pre elements', () {
      const source = '<pre>Première ligne\n    deuxième\tligne</pre>';

      final pages = paginator.paginate(source);
      final text = pages
          .map((page) => html_parser.parse(page).body!.text)
          .join();

      expect(text, 'Première ligne\n    deuxième\tligne');
    });

    test('preserves br elements when splitting a long paragraph', () {
      final segments = List.generate(
        60,
        (index) =>
            'Segment $index avec suffisamment de texte pour occuper plusieurs lignes.',
      );
      final source = '<p>DEBUT ${segments.join('<br>')} FIN</p>';

      final pages = paginator.paginate(source);
      final originalText = html_parser.parse(source).body!.text;
      final paginatedText = pages
          .map((page) => html_parser.parse(page).body!.text)
          .join();
      final breakCount = pages.fold<int>(
        0,
        (count, page) =>
            count + html_parser.parse(page).body!.querySelectorAll('br').length,
      );

      expect(pages.length, greaterThan(1));
      expect(breakCount, segments.length - 1);
      expect(paginatedText, originalText);
    });

  });
}
