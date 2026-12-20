import 'dart:convert';
import 'dart:typed_data';

import 'package:epubx/epubx.dart';

import '../Model/chapter_model.dart';

/// Parses an EpubBook into a flat chapter list with infinite nesting support
/// and extracts all images for rendering.
///
/// Uses multiple strategies to build the chapter list:
/// 1. NCX NavMap with recursive ChildNavigationPoints (handles nested TOCs)
/// 2. Falls back to epubx Chapters if NavMap is empty
/// 3. Falls back to spine order if both fail
class EpubContentParser {
  final EpubBook epubBook;
  late final List<LocalChapterModel> flatChapters;
  late final List<LocalChapterModel> readingDocuments;
  late final List<LocalChapterModel> navigationEntries;
  late final Map<String, Uint8List> imageMap;
  late final Map<String, int> _spineIndexByFile;

  EpubContentParser(this.epubBook) {
    flatChapters = _buildChapterList();
    readingDocuments = _buildReadingDocuments();
    navigationEntries = _mapNavigationEntries();
    imageMap = _extractImages();
    _spineIndexByFile = _buildSpineIndex();
  }

  /// Spine position of [chapterIndex], or -1 when it cannot be resolved —
  /// a chapter whose file is not in the spine, or an EPUB without one.
  int spineIndexForChapter(int chapterIndex) {
    if (chapterIndex < 0 || chapterIndex >= readingDocuments.length) {
      return -1;
    }
    final key = _fileKey(readingDocuments[chapterIndex].sourceHref);
    if (key.isEmpty) return -1;
    return _spineIndexByFile[key] ?? -1;
  }

  Map<String, int> _buildSpineIndex() {
    final index = <String, int>{};
    final spineItems = epubBook.Schema?.Package?.Spine?.Items;
    final manifest = epubBook.Schema?.Package?.Manifest?.Items;
    if (spineItems == null || manifest == null) return index;

    for (var i = 0; i < spineItems.length; i++) {
      final manifestItem =
          manifest.where((m) => m.Id == spineItems[i].IdRef).firstOrNull;
      final key = _fileKey(manifestItem?.Href ?? '');
      // First spine entry wins: a file listed twice is entered at its first
      // appearance, which is where a position in it starts.
      if (key.isNotEmpty) index.putIfAbsent(key, () => i);
    }
    return index;
  }

  /// Normalized full path used to match TOC, manifest and archive entries.
  /// Directory names are preserved and matching is case-insensitive.
  String _fileKey(String href) {
    return _navigationFileKey(href).toLowerCase();
  }

  /// Match a source against documents without confusing files that share
  /// the same basename in different directories.
  int _matchingDocumentIndex(
    String source,
    List<LocalChapterModel> documents,
  ) {
    final contextualKey = _canonicalNavigationKey(source);

    if (contextualKey != null) {
      final matches = <int>[];

      for (var i = 0; i < documents.length; i++) {
        if (_canonicalDocumentKey(documents[i].sourceHref) ==
            contextualKey) {
          matches.add(i);
        }
      }

      return matches.length == 1 ? matches.first : -1;
    }

    final key = _fileKey(source);
    if (key.isEmpty) return -1;

    final exactIndex = documents.indexWhere(
      (document) => _fileKey(document.sourceHref) == key,
    );
    if (exactIndex >= 0) return exactIndex;

    final basename = key.split('/').last;
    final matches = <int>[];

    for (var i = 0; i < documents.length; i++) {
      if (_fileKey(documents[i].sourceHref).split('/').last == basename) {
        matches.add(i);
      }
    }

    return matches.length == 1 ? matches.first : -1;
  }

  /// Matches a manifest href against navigation entries without treating
  /// the manifest href as a link relative to the NCX.
  int _matchingManifestDocumentIndex(
    String href,
    List<LocalChapterModel> documents,
  ) {
    final manifestKey = _canonicalDocumentKey(href);
    if (manifestKey == null) {
      return _matchingDocumentIndex(href, documents);
    }

    final matches = <int>[];
    for (var i = 0; i < documents.length; i++) {
      if (_canonicalNavigationKey(documents[i].sourceHref) == manifestKey) {
        matches.add(i);
      }
    }

    return matches.length == 1 ? matches.first : -1;
  }

  /// Resolves a manifest href from the OPF directory.
  /// EPUB 3 navigation paths have their first archive segment removed by
  /// NavigationReader, so the same segment is removed here.
  String? _canonicalDocumentKey(String href) {
    final contentDirectory =
        epubBook.Schema?.ContentDirectoryPath?.replaceAll('\\', '/');
    if (contentDirectory == null || contentDirectory.isEmpty) return null;

    final key = _navigationFileKey('$contentDirectory/$href');
    if (key.isEmpty) return null;

    final manifest = epubBook.Schema?.Package?.Manifest?.Items;
    final hasEpub3Navigation =
        manifest?.any((item) => item.Properties == 'nav') ?? false;

    if (!hasEpub3Navigation) return key.toLowerCase();

    final segments = key.split('/');
    if (segments.length > 1) segments.removeAt(0);
    return segments.join('/').toLowerCase();
  }

  /// Resolves a navigation source in the coordinate system used by
  /// NavigationReader: archive-relative for EPUB 3, NCX-relative for EPUB 2.
  String? _canonicalNavigationKey(String source) {
    if (source.isEmpty) return null;

    final schema = epubBook.Schema;
    final package = schema?.Package;
    final contentDirectory = schema?.ContentDirectoryPath?.replaceAll('\\', '/');
    if (package == null ||
        contentDirectory == null ||
        contentDirectory.isEmpty) {
      return null;
    }

    final manifest = package.Manifest?.Items;
    if (manifest == null) return null;

    final navItem =
        manifest.where((item) => item.Properties == 'nav').firstOrNull;

    if (navItem != null) {
      return _navigationFileKey(source).toLowerCase();
    }

    final tocId = package.Spine?.TableOfContents;
    if (tocId == null || tocId.isEmpty) return null;

    final ncxItem =
        manifest.where((item) => item.Id == tocId).firstOrNull;
    if (ncxItem?.Href == null || ncxItem!.Href!.isEmpty) return null;

    final ncxPath =
        _navigationFileKey('$contentDirectory/${ncxItem.Href}');
    if (ncxPath.isEmpty) return null;

    final ncxDirectory = ncxPath.contains('/')
        ? ncxPath.substring(0, ncxPath.lastIndexOf('/'))
        : '';

    return _navigationFileKey('$ncxDirectory/$source').toLowerCase();
  }

  /// Normalized full path used to identify repeated NCX file references.
  /// Unlike [_fileKey], this preserves case.
  String _navigationFileKey(String href) {
    if (href.isEmpty) return '';

    var path = href.split('#').first.split('?').first.replaceAll('\\', '/');
    try {
      path = Uri.decodeComponent(path);
    } on FormatException {
      // Keep the original path when URL encoding is invalid.
    }

    final segments = <String>[];
    for (final segment in path.split('/')) {
      if (segment.isEmpty || segment == '.') continue;
      if (segment == '..') {
        if (segments.isNotEmpty && segments.last != '..') {
          segments.removeLast();
        } else {
          segments.add(segment);
        }
      } else {
        segments.add(segment);
      }
    }

    return segments.join('/');
  }

  List<LocalChapterModel> _buildChapterList() {
    // Strategy 1: Build from NCX NavMap (supports nested navPoints)
    final navPoints = epubBook.Schema?.Navigation?.NavMap?.Points;
    if (navPoints != null && navPoints.isNotEmpty) {
      final list = <LocalChapterModel>[];
      _flattenNavPoints(navPoints, list, 0);
      if (list.isNotEmpty) return list;
    }

    // Strategy 2: Use epubx Chapters (works for simple flat TOCs)
    if (epubBook.Chapters != null && epubBook.Chapters!.isNotEmpty) {
      final list = <LocalChapterModel>[];
      _flattenEpubChapters(epubBook.Chapters!, list, 0);
      if (list.isNotEmpty) return list;
    }

    // Strategy 3: Fall back to spine order (catches EPUBs with no/broken TOC)
    return _buildFromSpine();
  }

  /// Recursively flatten NCX navigation points — handles infinite nesting.
  void _flattenNavPoints(
    List<EpubNavigationPoint> points,
    List<LocalChapterModel> list,
    int depth, [
    Set<String>? seenFiles,
  ]) {
    seenFiles ??= <String>{};

    for (final point in points) {
      final title = point.NavigationLabels?.isNotEmpty == true
          ? point.NavigationLabels!.first.Text ?? '...'
          : '...';
      final source = point.Content?.Source ?? '';
      final fileKey = _navigationFileKey(source);
      final alreadyListed = fileKey.isNotEmpty && !seenFiles.add(fileKey);

      if (!alreadyListed) {
        final htmlContent = _resolveContentBySource(source);

        if (source.isEmpty && htmlContent.isEmpty) {
          // Section wrapper with no content — generate a centered title page.
          list.add(LocalChapterModel(
            chapter: title,
            htmlContent: '',
            isSectionTitle: true,
            depth: depth,
            sourceHref: source,
          ));
        } else {
          list.add(LocalChapterModel(
            chapter: title,
            htmlContent: htmlContent,
            depth: depth,
            sourceHref: source,
          ));
        }
      }

      // Recurse even when this navigation point references an existing file.
      if (point.ChildNavigationPoints != null &&
          point.ChildNavigationPoints!.isNotEmpty) {
        _flattenNavPoints(
          point.ChildNavigationPoints!,
          list,
          depth + 1,
          seenFiles,
        );
      }
    }
  }

  /// Resolve a TOC source path to actual HTML content from the EPUB.
  String _resolveContentBySource(String source) {
    if (source.isEmpty) {
      return '';
    }

    final cleanSource = source.split('#').first;
    final htmlFiles = epubBook.Content?.Html;

    if (htmlFiles == null) {
      return '';
    }

    final sourceCandidates = <String>{cleanSource};
    try {
      sourceCandidates.add(Uri.decodeComponent(cleanSource));
    } on FormatException {
      // Keep the original path if the EPUB contains invalid URL encoding.
    }

    for (final candidate in sourceCandidates) {
      if (htmlFiles.containsKey(candidate)) {
        final result = htmlFiles[candidate]?.Content ?? '';
        return result;
      }
    }

    // Retry with normalized separators, preserving the exact-match
    // behavior above for EPUBs that already use matching paths.
    final normalizedCandidates = sourceCandidates
        .map((candidate) => candidate.replaceAll('\\', '/'))
        .toSet();

    for (final entry in htmlFiles.entries) {
      final normalizedKey = entry.key.replaceAll('\\', '/');
      if (normalizedCandidates.contains(normalizedKey)) {
        final result = entry.value.Content ?? '';
        return result;
      }
    }

    final filenames = normalizedCandidates
        .map((candidate) => candidate.split('/').last.toLowerCase())
        .toSet();

    final filenameMatches = htmlFiles.entries.where((entry) {
      final normalizedKey = entry.key.replaceAll('\\', '/').toLowerCase();
      return filenames.contains(normalizedKey.split('/').last);
    }).toList();

    if (filenameMatches.length == 1) {
      return filenameMatches.first.value.Content ?? '';
    }

    return '';
  }

  /// Flatten epubx EpubChapter objects (fallback).
  void _flattenEpubChapters(
      List<EpubChapter> chapters, List<LocalChapterModel> list, int depth) {
    for (final chapter in chapters) {
      list.add(LocalChapterModel(
        chapter: chapter.Title ?? '...',
        htmlContent: chapter.HtmlContent ?? '',
        depth: depth,
        sourceHref: chapter.ContentFileName ?? '',
      ));
      if (chapter.SubChapters != null && chapter.SubChapters!.isNotEmpty) {
        _flattenEpubChapters(chapter.SubChapters!, list, depth + 1);
      }
    }
  }

  /// Build the actual reading sequence from the EPUB spine.
  ///
  /// The navigation table of contents is deliberately not used as the
  /// reading sequence: a TOC entry may point to a title-only document while
  /// the chapter text is stored in the following spine document.
  List<LocalChapterModel> _buildReadingDocuments() {
    final spineItems = epubBook.Schema?.Package?.Spine?.Items;
    final manifest = epubBook.Schema?.Package?.Manifest?.Items;

    if (spineItems == null || manifest == null) {
      return List<LocalChapterModel>.from(flatChapters);
    }

    final documents = <LocalChapterModel>[];
    var currentTitle = '';

    for (final spineItem in spineItems) {
      if (spineItem.IsLinear == false) continue;

      final manifestItem =
          manifest.where((item) => item.Id == spineItem.IdRef).firstOrNull;
      if (manifestItem == null) continue;

      final href = manifestItem.Href ?? '';
      if (href.isEmpty) continue;

      final properties =
          (manifestItem.Properties ?? '').toLowerCase().split(RegExp(r'\s+'));
      final lowerHref = href.toLowerCase().replaceAll('\\', '/');
      final isNavigationDocument = properties.contains('nav') ||
          RegExp(r'(^|/)(nav|toc)\.(xhtml|html)$').hasMatch(lowerHref);
      if (isNavigationDocument) continue;

      final mediaType = (manifestItem.MediaType ?? '').toLowerCase();
      if (mediaType.isNotEmpty &&
          mediaType != 'application/xhtml+xml' &&
          mediaType != 'text/html') {
        continue;
      }

      final content = _resolveContentBySource(href);
      if (content.trim().isEmpty) continue;

      final navigationIndex =
          _matchingManifestDocumentIndex(href, flatChapters);
      final navigationPoint =
          navigationIndex >= 0 ? flatChapters[navigationIndex] : null;

      if (navigationPoint != null && navigationPoint.chapter.isNotEmpty) {
        currentTitle = navigationPoint.chapter;
      }

      final title = navigationPoint?.chapter ??
          (currentTitle.isNotEmpty
              ? currentTitle
              : 'Chapter ${documents.length + 1}');

      documents.add(LocalChapterModel(
        chapter: title,
        htmlContent: content,
        depth: navigationPoint?.depth ?? 0,
        sourceHref: href,
      ));
    }

    return documents;
  }

  /// Link each TOC entry to the corresponding document in the spine.
  List<LocalChapterModel> _mapNavigationEntries() {
    return flatChapters.map((entry) {
      final targetIndex =
          _matchingDocumentIndex(entry.sourceHref, readingDocuments);

      return LocalChapterModel(
        chapter: entry.chapter,
        htmlContent: entry.htmlContent,
        isSectionTitle: entry.isSectionTitle,
        depth: entry.depth,
        sourceHref: entry.sourceHref,
        readingIndex: targetIndex,
      );
    }).toList();
  }

  /// Build chapter list from spine order (last resort).
  List<LocalChapterModel> _buildFromSpine() {
    final list = <LocalChapterModel>[];
    final htmlFiles = epubBook.Content?.Html;
    if (htmlFiles == null) return list;

    // Use spine order
    final spineItems = epubBook.Schema?.Package?.Spine?.Items;
    final manifest = epubBook.Schema?.Package?.Manifest?.Items;

    if (spineItems != null && manifest != null) {
      for (final spineItem in spineItems) {
        final manifestItem =
            manifest.where((m) => m.Id == spineItem.IdRef).firstOrNull;
        if (manifestItem == null) continue;
        final href = manifestItem.Href ?? '';
        if (href.isEmpty) continue;

        final content = _resolveContentBySource(href);
        if (content.isEmpty) continue;

        // Skip nav pages
        if (href.contains('nav')) continue;

        list.add(LocalChapterModel(
          chapter: 'Chapter ${list.length + 1}',
          htmlContent: content,
          depth: 0,
          sourceHref: href,
        ));
      }
    } else {
      // No spine — just dump all HTML files
      for (final entry in htmlFiles.entries) {
        if (entry.key.contains('nav')) continue;
        list.add(LocalChapterModel(
          chapter: entry.key.split('/').last.replaceAll('.xhtml', ''),
          htmlContent: entry.value.Content ?? '',
          depth: 0,
          sourceHref: entry.key,
        ));
      }
    }

    return list;
  }

  Map<String, Uint8List> _extractImages() {
    final map = <String, Uint8List>{};
    final images = epubBook.Content?.Images;
    if (images != null) {
      for (final entry in images.entries) {
        if (entry.value.Content != null) {
          map[entry.key] = Uint8List.fromList(entry.value.Content!);
        }
      }
    }
    return map;
  }

  Uint8List? resolveImage(String src) {
    if (imageMap.containsKey(src)) return imageMap[src];

    final filename = src.split('/').last.split('?').first;
    for (final entry in imageMap.entries) {
      if (entry.key.endsWith(filename)) return entry.value;
    }

    final normalized = src.replaceAll(RegExp(r'^(\.\./)+'), '');
    if (imageMap.containsKey(normalized)) return imageMap[normalized];
    for (final entry in imageMap.entries) {
      if (entry.key.endsWith(normalized)) return entry.value;
    }

    return null;
  }

  String resolveImagesInHtml(String html) {
    return html.replaceAllMapped(
      RegExp(r'''src\s*=\s*["']([^"']+)["']'''),
      (match) {
        final src = match.group(1)!;
        if (src.startsWith('data:')) return match.group(0)!;
        final bytes = resolveImage(src);
        if (bytes != null) {
          final mimeType = _getMimeType(src);
          final base64Str = base64Encode(bytes);
          return 'src="data:$mimeType;base64,$base64Str"';
        }
        return match.group(0)!;
      },
    );
  }

  static String _getMimeType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.svg')) return 'image/svg+xml';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.bmp')) return 'image/bmp';
    return 'image/png';
  }
}
