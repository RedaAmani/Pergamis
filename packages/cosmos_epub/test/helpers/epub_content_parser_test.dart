import 'package:cosmos_epub/Helpers/epub_content_parser.dart';
import 'package:epubx/epubx.dart';
import 'package:epubx/src/readers/package_reader.dart';
import 'package:xml/xml.dart';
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

EpubBook _bookWithReadingSpine() {
  final documents = <String, String>{
    'Text/chapter1-title.xhtml':
        '<html><body><h1>Un corps en mouvement</h1></body></html>',
    'Text/chapter1-body.xhtml':
        '<html><body><p>Agatha Pança s’installa dans le siège du pilote.</p></body></html>',
    'Text/chapter2-title.xhtml':
        '<html><body><h1>Reste en mouvement</h1></body></html>',
    'Text/chapter2-body.xhtml':
        '<html><body><p>Le mouvement continue.</p></body></html>',
  };

  final book = _book([
    _point('Un corps en mouvement',
        source: 'Text/chapter1-title.xhtml#chapter1'),
    _point('Reste en mouvement', source: 'Text/chapter2-title.xhtml#chapter2'),
  ]);

  book.Content!.Html = documents.map(
    (path, content) => MapEntry(
      path,
      EpubTextContentFile()..Content = content,
    ),
  );

  final manifestItems = <EpubManifestItem>[];
  final spineItems = <EpubSpineItemRef>[];
  var index = 0;

  for (final href in documents.keys) {
    final id = 'item$index';
    manifestItems.add(
      EpubManifestItem()
        ..Id = id
        ..Href = href
        ..MediaType = 'application/xhtml+xml',
    );
    spineItems.add(EpubSpineItemRef()..IdRef = id);
    index++;
  }

  book.Schema!.Package = EpubPackage()
    ..Manifest = (EpubManifest()..Items = manifestItems)
    ..Spine = (EpubSpine()..Items = spineItems);

  return book;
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
    test('builds reading documents in spine order independently of the TOC',
        () {
      final parser = EpubContentParser(_bookWithReadingSpine());

      expect(parser.flatChapters, hasLength(2));
      expect(parser.readingDocuments, hasLength(4));

      expect(
        parser.readingDocuments.map((document) => document.chapter).toList(),
        [
          'Un corps en mouvement',
          'Un corps en mouvement',
          'Reste en mouvement',
          'Reste en mouvement',
        ],
      );

      expect(parser.readingDocuments[1].htmlContent, contains('Agatha Pança'));
      expect(parser.readingDocuments[3].htmlContent,
          contains('Le mouvement continue'));

      expect(
        parser.navigationEntries.map((entry) => entry.readingIndex).toList(),
        [0, 2],
      );

      expect(
        List.generate(
          parser.readingDocuments.length,
          parser.spineIndexForChapter,
        ),
        [0, 1, 2, 3],
      );
      expect(parser.spineIndexForChapter(-1), -1);
      expect(parser.spineIndexForChapter(4), -1);
    });
  });

  group('PackageReader spine linear attribute', () {
    test('interprets absent, yes and no values correctly', () {
      final document = XmlDocument.parse('''
        <spine>
          <itemref idref="absent"/>
          <itemref idref="yes" linear="yes"/>
          <itemref idref="no" linear="no"/>
        </spine>
      ''');

      final spine = PackageReader.readSpine(document.rootElement);

      expect(
        spine.Items!.map((item) => item.IsLinear).toList(),
        [true, true, false],
      );
    });
  });

  test('excludes non-linear documents from the reading sequence', () {
    final book = _bookWithReadingSpine();
    book.Schema!.Package!.Spine!.Items![1].IsLinear = false;

    final parser = EpubContentParser(book);

    expect(parser.readingDocuments, hasLength(3));
    expect(
      parser.navigationEntries.map((entry) => entry.readingIndex).toList(),
      [0, 1],
    );
    expect(
      List.generate(
        parser.readingDocuments.length,
        parser.spineIndexForChapter,
      ),
      [0, 2, 3],
    );
  });

  test('does not restore non-linear documents when none are linear', () {
    final book = _bookWithReadingSpine();
    for (final item in book.Schema!.Package!.Spine!.Items!) {
      item.IsLinear = false;
    }

    final parser = EpubContentParser(book);

    expect(parser.readingDocuments, isEmpty);
  });

  group('Duplicate filenames in the reading spine', () {
    test('keeps same-named documents distinct across directories', () {
      final documents = <String, String>{
        'Text/chapter.xhtml': '<html><body>Premier chapitre</body></html>',
        'Other/chapter.xhtml': '<html><body>Deuxième chapitre</body></html>',
      };

      final book = _book([
        _point('Premier chapitre', source: 'Text/chapter.xhtml'),
        _point('Deuxième chapitre', source: 'Other/chapter.xhtml'),
      ]);

      book.Content!.Html = documents.map(
        (path, content) => MapEntry(
          path,
          EpubTextContentFile()..Content = content,
        ),
      );

      final manifest = <EpubManifestItem>[];
      final spine = <EpubSpineItemRef>[];

      var index = 0;
      for (final href in documents.keys) {
        final id = 'duplicate$index';
        manifest.add(
          EpubManifestItem()
            ..Id = id
            ..Href = href
            ..MediaType = 'application/xhtml+xml',
        );
        spine.add(EpubSpineItemRef()..IdRef = id);
        index++;
      }

      book.Schema!.Package = EpubPackage()
        ..Manifest = (EpubManifest()..Items = manifest)
        ..Spine = (EpubSpine()..Items = spine);

      final parser = EpubContentParser(book);

      expect(parser.readingDocuments, hasLength(2));
      expect(
        parser.readingDocuments.map((document) => document.htmlContent),
        [
          contains('Premier chapitre'),
          contains('Deuxième chapitre'),
        ],
      );
      expect(
        parser.navigationEntries.map((entry) => entry.readingIndex).toList(),
        [0, 1],
      );
    });

    test('keeps spine documents when the TOC basename is ambiguous', () {
      final book = _book([
        _point('Chapitre ambigu', source: 'chapter.xhtml'),
      ]);

      final documents = <String, String>{
        'Text/chapter.xhtml':
            '<html><body>Texte du premier chapitre</body></html>',
        'Other/chapter.xhtml':
            '<html><body>Texte du deuxième chapitre</body></html>',
      };

      book.Content!.Html = documents.map(
        (path, content) => MapEntry(
          path,
          EpubTextContentFile()..Content = content,
        ),
      );

      final manifest = <EpubManifestItem>[];
      final spine = <EpubSpineItemRef>[];

      var index = 0;
      for (final href in documents.keys) {
        final id = 'ambiguous$index';
        manifest.add(
          EpubManifestItem()
            ..Id = id
            ..Href = href
            ..MediaType = 'application/xhtml+xml',
        );
        spine.add(EpubSpineItemRef()..IdRef = id);
        index++;
      }

      book.Schema!.Package = EpubPackage()
        ..Manifest = (EpubManifest()..Items = manifest)
        ..Spine = (EpubSpine()..Items = spine);

      final parser = EpubContentParser(book);

      expect(parser.readingDocuments, hasLength(2));
      expect(
        parser.readingDocuments.map((document) => document.htmlContent),
        [
          contains('Texte du premier chapitre'),
          contains('Texte du deuxième chapitre'),
        ],
      );
      expect(parser.navigationEntries.single.readingIndex, -1);
    });
  });
}
