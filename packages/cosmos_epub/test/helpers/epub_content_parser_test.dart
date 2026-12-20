import 'package:cosmos_epub/Helpers/epub_content_parser.dart';
import 'package:epubx/epubx.dart';
import 'package:flutter_test/flutter_test.dart';

EpubNavigationPoint _point(
  String title, {
  String source = '',
  List<EpubNavigationPoint> children = const [],
}) {
  return EpubNavigationPoint()
    ..NavigationLabels = [EpubNavigationLabel()..Text = title]
    ..Content = (EpubNavigationContent()..Source = source)
    ..ChildNavigationPoints = children;
}

EpubBook _book(List<EpubNavigationPoint> points) {
  final content = EpubContent()
    ..Html = {
      'Text/chapter.xhtml': EpubTextContentFile()..Content = 'Chapitre',
      'Text/section.xhtml': EpubTextContentFile()..Content = 'Section',
      'Other/chapter.xhtml': EpubTextContentFile()..Content = 'Autre fichier',
      'Text/Chapter 1.xhtml': EpubTextContentFile()
        ..Content = 'Chapitre encodé',
    };

  final schema = EpubSchema()
    ..Navigation = EpubNavigation()
    ..Navigation!.NavMap = EpubNavigationMap()
    ..Navigation!.NavMap!.Points = points;

  return EpubBook()
    ..Schema = schema
    ..Content = content;
}

void main() {
  group('EpubContentParser NCX deduplication', () {
    test('keeps only one entry for repeated references to the same file', () {
      final parser = EpubContentParser(_book([
        _point('Page 1', source: 'Text/chapter.xhtml#page_1'),
        _point('Page 2', source: 'Text/chapter.xhtml#page_2'),
        _point('Page 3', source: 'Text/chapter.xhtml#page_3'),
      ]));

      expect(parser.flatChapters, hasLength(1));
      expect(parser.flatChapters.first.chapter, 'Page 1');
      expect(parser.flatChapters.first.htmlContent, 'Chapitre');
    });

    test('deduplicates URL-encoded paths after decoding', () {
      final parser = EpubContentParser(_book([
        _point('Début', source: 'Text/Chapter%201.xhtml#page_1'),
        _point('Suite', source: 'Text/Chapter%201.xhtml#page_2'),
      ]));

      expect(parser.flatChapters, hasLength(1));
      expect(parser.flatChapters.first.htmlContent, 'Chapitre encodé');
    });

    test('resolves Windows-style backslash paths', () {
      final parser = EpubContentParser(_book([
        _point('Chapitre', source: r'Text\chapter.xhtml#page_1'),
      ]));

      expect(parser.flatChapters, hasLength(1));
      expect(parser.flatChapters.first.htmlContent, 'Chapitre');
    });

    test('resolves URL-encoded filenames with Windows separators', () {
      final parser = EpubContentParser(_book([
        _point('Chapitre encodé', source: r'Text\Chapter%201.xhtml#page_1'),
      ]));

      expect(parser.flatChapters, hasLength(1));
      expect(parser.flatChapters.first.htmlContent, 'Chapitre encodé');
    });

    test('keeps files with the same name in different directories', () {
      final parser = EpubContentParser(_book([
        _point('Chapitre', source: 'Text/chapter.xhtml#page_1'),
        _point('Autre chapitre', source: 'Other/chapter.xhtml#page_1'),
      ]));

      expect(parser.flatChapters, hasLength(2));
      expect(parser.flatChapters[0].htmlContent, 'Chapitre');
      expect(parser.flatChapters[1].htmlContent, 'Autre fichier');
    });

    test('visits children of duplicate entries and keeps source-less sections',
        () {
      final parser = EpubContentParser(_book([
        _point('Chapitre', source: 'Text/chapter.xhtml#page_1'),
        _point(
          'Page suivante',
          source: 'Text/chapter.xhtml#page_2',
          children: [
            _point('Sous-section', source: 'Text/section.xhtml'),
          ],
        ),
        _point('Partie sans fichier'),
      ]));

      expect(parser.flatChapters, hasLength(3));
      expect(parser.flatChapters.map((chapter) => chapter.chapter).toList(), [
        'Chapitre',
        'Sous-section',
        'Partie sans fichier',
      ]);
      expect(parser.flatChapters[1].depth, 1);
      expect(parser.flatChapters[2].isSectionTitle, isTrue);
    });
  });
}
