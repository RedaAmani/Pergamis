import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';

import 'package:cosmos_epub/Component/highlight_toolbar.dart';
import 'package:cosmos_epub/Helpers/epub_content_parser.dart';
import 'package:cosmos_epub/Helpers/html_paginator.dart';
import 'package:cosmos_epub/Helpers/html_text_builder.dart';
import 'package:cosmos_epub/Helpers/highlight_text_matcher.dart';
import 'package:cosmos_epub/Helpers/progress_mapping.dart';
import 'package:cosmos_epub/Model/highlight_model.dart';
import 'package:cosmos_epub/PageFlip/builders/builder.dart' as flip_cache;
import 'package:cosmos_epub/PageFlip/page_flip_widget.dart';
import 'package:cosmos_epub/Helpers/functions.dart';
import 'package:fading_edge_scrollview/fading_edge_scrollview.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

// Soft hyphen — Flutter's native Text/RichText breaks lines here.
// flutter_html strips these, so we use HtmlTextBuilder (native RichText) instead.
const _shyChar = '\u00AD';
const _vowels = 'aeiouyAEIOUYаеёиоуыэюяАЕЁИОУЫЭЮЯ';

// Uzbek digraphs that must never be split
const _uzDigraphs = [
  'ch',
  'sh',
  "g'",
  "o'",
  "gʻ",
  "oʻ",
  'Ch',
  'Sh',
  "G'",
  "O'",
  "Gʻ",
  "Oʻ",
  'CH',
  'SH'
];

bool _isVowel(String c) => _vowels.contains(c);

/// Get the length of digraph starting at position i, or 1 if not a digraph.
int _charLen(String word, int i) {
  for (final dg in _uzDigraphs) {
    if (i + dg.length <= word.length &&
        word.substring(i, i + dg.length) == dg) {
      return dg.length;
    }
  }
  return 1;
}

/// Inserts soft hyphens into words for better justified text line-breaking.
/// Respects Uzbek digraphs (ch, sh, ng, g', o') — never breaks them apart.
/// Uses - as visible hyphen at break points via Unicode soft hyphen (\u00AD).
String _hyphenateWord(String word) {
  if (word.length < 5) return word;

  // First, tokenize into logical characters (digraphs count as one)
  final tokens = <String>[];
  int i = 0;
  while (i < word.length) {
    final len = _charLen(word, i);
    tokens.add(word.substring(i, i + len));
    i += len;
  }

  if (tokens.length < 4) return word;

  // Classify each token as vowel or consonant
  // For digraphs: o' is vowel, g' is consonant, ch/sh/ng are consonant
  bool tokenIsVowel(String t) {
    if (t == "o'" || t == "oʻ" || t == "O'" || t == "Oʻ") return true;
    if (t.length == 1) return _isVowel(t);
    return false; // ch, sh, ng, g' are consonants
  }

  final buf = StringBuffer();
  for (int ti = 0; ti < tokens.length; ti++) {
    // Don't insert break in first 2 or last 2 tokens
    if (ti >= 2 && ti <= tokens.length - 2) {
      final prev = tokens[ti - 1];
      final cur = tokens[ti];
      final next = ti + 1 < tokens.length ? tokens[ti + 1] : '';
      final prevIsV = tokenIsVowel(prev);
      final curIsC = !tokenIsVowel(cur);
      final nextIsV = next.isNotEmpty && tokenIsVowel(next);

      // V|CV — break before single consonant between vowels
      if (prevIsV && curIsC && nextIsV) {
        buf.write(_shyChar);
      }
      // CC|CV — break between consonant cluster before vowel
      else if (!tokenIsVowel(prev) && curIsC && nextIsV) {
        buf.write(_shyChar);
      }
    }
    buf.write(tokens[ti]);
  }
  return buf.toString();
}

/// Inserts soft hyphens into text content between HTML tags.
String _hyphenateHtml(String html) {
  return html.replaceAllMapped(
    RegExp(r'>([^<]+)<'),
    (match) {
      final text = match.group(1)!;
      if (text.trim().isEmpty) return match.group(0)!;
      final hyphenated = text.replaceAllMapped(
        RegExp(r"[a-zA-Zа-яА-Яʻ']{5,}"),
        (m) => _hyphenateWord(m.group(0)!),
      );
      return '>$hyphenated<';
    },
  );
}

class PagingTextHandler {
  final Function paginate;

  PagingTextHandler({required this.paginate});
}

class PagingWidget extends StatefulWidget {
  final String htmlContent;
  final EpubContentParser? contentParser;
  final String bookId;
  final int chapterIndex;
  final String rawFontFamily;
  final String copySelectedTextLabel;
  final String selectAllTextLabel;
  final String removeHighlightLabel;
  final Color accentColor;
  final Color backgroundColor;
  final String chapterTitle;
  final int totalChapters;
  final int starterPageIndex;

  /// Where in the chapter to open, as 0-1. Set when the position came from a
  /// sync source, which knows a share of the book but no page — pages only
  /// exist once the chapter is laid out for this screen and font size.
  final double? starterPageFraction;
  final TextStyle style;
  final Function handlerCallback;
  final VoidCallback onTextTap;
  final Function(int, int) onPageFlip;
  final Function(int, int) onLastPage;
  final Function(int, int)? onFirstPageBack;

  /// Page HTML of the laid-out chapter and the page it opens on.
  final void Function(List<String> pageHtmls, int initialIndex)? onPaginated;
  final Widget? lastWidget;

  const PagingWidget({
    super.key,
    required this.htmlContent,
    this.contentParser,
    this.bookId = '',
    this.chapterIndex = 0,
    this.rawFontFamily = 'Segoe',
    this.copySelectedTextLabel = 'Copy selected text',
    this.selectAllTextLabel = 'Select all text',
    this.removeHighlightLabel = 'Remove highlight',
    this.accentColor = Colors.indigoAccent,
    this.backgroundColor = Colors.white,
    this.style = const TextStyle(
      color: Colors.black,
      fontSize: 30,
    ),
    required this.handlerCallback(PagingTextHandler handler),
    required this.onTextTap,
    required this.onPageFlip,
    required this.onLastPage,
    this.onFirstPageBack,
    this.onPaginated,
    this.starterPageIndex = 0,
    this.starterPageFraction,
    required this.chapterTitle,
    required this.totalChapters,
    this.lastWidget,
  });

  @override
  _PagingWidgetState createState() => _PagingWidgetState();
}

class _PagingWidgetState extends State<PagingWidget> {
  List<String> _pageHtmls = [];
  List<Widget> pages = [];
  int _currentPageIndex = 0;
  Future<void> paginateFuture = Future.value(true);
  late RenderBox _initializedRenderBox;

  final _pageKey = GlobalKey();
  final _pageController = GlobalKey<PageFlipWidgetState>();

  @override
  void initState() {
    rePaginate();
    var handler = PagingTextHandler(paginate: rePaginate);
    widget.handlerCallback(handler);
    super.initState();
  }

  rePaginate() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _initializedRenderBox = context.findRenderObject() as RenderBox;
        paginateFuture = _paginate();
      });
    });
  }

  Future<void> _paginate() async {
    final pageSize = _initializedRenderBox.size;
    final textDirection = RTLHelper.getTextDirection(widget.htmlContent);

    // Resolve EPUB images to inline base64 data URIs
    String resolvedHtml = widget.htmlContent;
    if (widget.contentParser != null) {
      resolvedHtml = widget.contentParser!.resolveImagesInHtml(resolvedHtml);
    }

    // Split HTML into page-sized chunks (before hyphenation so measurement is clean)
    final paginator = HtmlPaginator(
      pageWidth: pageSize.width - 40.w,
      pageHeight: pageSize.height - 100.h,
      fontSize: widget.style.fontSize ?? 17.0,
      fontFamily: widget.rawFontFamily,
      fontPackage: 'cosmos_epub',
      textDirection: textDirection,
    );

    _pageHtmls = paginator.paginate(resolvedHtml);

    // Insert soft hyphens AFTER pagination — applied to text that goes
    // directly to native RichText (not flutter_html which strips \u00AD)
    _pageHtmls = _pageHtmls.map((h) => _hyphenateHtml(h)).toList();

    final pageHtmlCount = _pageHtmls.length;

    pages = _pageHtmls.map((pageHtml) {
      return _HighlightablePage(
        pageHtml: pageHtml,
        chapterTitle: widget.chapterTitle,
        style: widget.style,
        rawFontFamily: widget.rawFontFamily,
        bookId: widget.bookId,
        chapterIndex: widget.chapterIndex,
        accentColor: widget.accentColor,
        backgroundColor: widget.backgroundColor,
        copySelectedTextLabel: widget.copySelectedTextLabel,
        selectAllTextLabel: widget.selectAllTextLabel,
        removeHighlightLabel: widget.removeHighlightLabel,
        onTextTap: widget.onTextTap,
      );
    }).toList();

    final pageHtmls = List<String>.unmodifiable(_pageHtmls);
    final initialIndex = _resolveInitialIndex(pageHtmlCount);
    _currentPageIndex = initialIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.onPaginated?.call(pageHtmls, initialIndex);
    });

    // Report the resolved page, so a jumped-to position is recorded like any
    // other and does not fall back to the chapter start on the next open.
    if (widget.starterPageFraction != null && pageHtmlCount > 0) {
      final resolved = _resolveInitialIndex(pageHtmlCount);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _currentPageIndex = resolved;
        widget.onPageFlip(resolved, pageHtmlCount);
      });
    }
  }

  int _resolveInitialIndex(int pageCount) {
    if (pageCount <= 0) return 0;

    final fraction = widget.starterPageFraction;
    if (fraction != null) return pageIndexForFraction(fraction, pageCount);

    final start = widget.starterPageIndex;
    if (start == -1) return pageCount - 1;
    return start > 0 && start < pageCount ? start : 0;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
        future: paginateFuture,
        builder: (context, snapshot) {
          switch (snapshot.connectionState) {
            case ConnectionState.waiting:
              {
                return Center(
                    child: CupertinoActivityIndicator(
                  color: Theme.of(context).primaryColor,
                  radius: 30.r,
                ));
              }
            default:
              {
                if (pages.isEmpty) {
                  return const Center(child: Text('No content'));
                }
                return Stack(
                  children: [
                    Column(
                      children: [
                        Expanded(
                          child: SizedBox.expand(
                            key: _pageKey,
                            child: PageFlipWidget(
                              key: _pageController,
                              initialIndex:
                                  _resolveInitialIndex(_pageHtmls.length),
                              onTap: widget.onTextTap,
                              onPageFlip: (pageIndex, {bool? isForward}) {
                                final previousPageIndex = _currentPageIndex;
                                _currentPageIndex = pageIndex;
                                widget.onPageFlip(pageIndex, pages.length);
                                // Forward on last page → onLastPage
                                if (isForward == true &&
                                    previousPageIndex == pages.length - 1 &&
                                    pageIndex == previousPageIndex) {
                                  widget.onLastPage(pageIndex, pages.length);
                                }
                                // Backward on first page → onFirstPage
                                if (isForward == false &&
                                    pageIndex == 0 &&
                                    previousPageIndex == 0) {
                                  widget.onFirstPageBack
                                      ?.call(pageIndex, pages.length);
                                }
                              },
                              backgroundColor: widget.backgroundColor,
                              lastPage: widget.lastWidget,
                              children: pages,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }
          }
        });
  }
}

class _HighlightablePage extends StatefulWidget {
  final String pageHtml;
  final String chapterTitle;
  final TextStyle style;
  final String rawFontFamily;
  final String bookId;
  final int chapterIndex;
  final Color accentColor;
  final Color backgroundColor;
  final String copySelectedTextLabel;
  final String selectAllTextLabel;
  final String removeHighlightLabel;
  final VoidCallback onTextTap;

  const _HighlightablePage({
    required this.pageHtml,
    this.chapterTitle = '',
    required this.style,
    this.rawFontFamily = 'Segoe',
    required this.bookId,
    required this.chapterIndex,
    this.accentColor = Colors.indigoAccent,
    this.backgroundColor = Colors.white,
    required this.copySelectedTextLabel,
    required this.selectAllTextLabel,
    required this.removeHighlightLabel,
    required this.onTextTap,
  });

  @override
  State<_HighlightablePage> createState() => _HighlightablePageState();
}

class _HighlightablePageState extends State<_HighlightablePage> {
  final _scrollController = ScrollController();
  String _lastSelectedText = '';
  HighlightModel? _selectedHighlight;
  Offset? _tapDownPos;
  int _tappedParagraphStart = 0;
  int _tappedParagraphEnd = -1;
  HtmlTextBuilder? _lastBuilder;

  List<Widget> _buildContent() {
    // Build once to get the page key from accumulated block text
    final tempBuilder = HtmlTextBuilder(
      fontSize: widget.style.fontSize ?? 17.0,
      fontFamily: widget.rawFontFamily,
      fontPackage: 'cosmos_epub',
      textColor: widget.style.color ?? Colors.black,
      accentColor: widget.accentColor,
      onTextTap: widget.onTextTap,
    );
    tempBuilder.build(widget.pageHtml);
    final pageKey =
        HighlightModel.makeParagraphKey(tempBuilder.lastBuiltCleanText);

    // Now build with highlights loaded using that key
    final pageHighlights = widget.bookId.isNotEmpty
        ? HighlightStorage.getParagraphHighlights(
            widget.bookId, widget.chapterIndex, pageKey)
        : <HighlightModel>[];

    _lastBuilder = HtmlTextBuilder(
      fontSize: widget.style.fontSize ?? 17.0,
      fontFamily: widget.rawFontFamily,
      fontPackage: 'cosmos_epub',
      textColor: widget.style.color ?? Colors.black,
      accentColor: widget.accentColor,
      onTextTap: widget.onTextTap,
      highlights: pageHighlights,
      onParagraphTapped: (start, end) {
        _tappedParagraphStart = start;
        _tappedParagraphEnd = end;
      },
      onHighlightChanged: () {
        // Clear cached page images so flip animation shows updated highlights
        flip_cache.imageData.clear();
        if (mounted) setState(() {});
      },
    );

    return _lastBuilder!.build(widget.pageHtml);
  }

  void _addHighlight(String selectedText, Color color) {
    if (selectedText.isEmpty || widget.bookId.isEmpty) return;

    final builtText = _lastBuilder?.lastBuiltCleanText ?? '';
    if (builtText.isEmpty) return;

    final range = HighlightTextMatcher.findRange(
      selectedText,
      builtText,
      preferredStart: _tappedParagraphEnd > _tappedParagraphStart
          ? _tappedParagraphStart
          : null,
      preferredEnd: _tappedParagraphEnd > _tappedParagraphStart
          ? _tappedParagraphEnd
          : null,
    );
    if (range == null) return;

    final pageKey = HighlightModel.makeParagraphKey(builtText);
    final originalSelectedText = builtText.substring(range.$1, range.$2);

    final highlight = HighlightModel(
      id: HighlightModel.generateId(),
      bookId: widget.bookId,
      chapterIndex: widget.chapterIndex,
      paragraphKey: pageKey,
      startIndex: range.$1,
      endIndex: range.$2,
      selectedText: originalSelectedText,
      colorValue: color.toARGB32(),
    );

    HighlightStorage.addOrUpdate(highlight);
    _selectedHighlight = highlight;
    flip_cache.imageData.clear();
    setState(() {});
  }

  HighlightModel? _findSelectedHighlight(String selectedText) {
    if (selectedText.isEmpty || widget.bookId.isEmpty) {
      return null;
    }

    final builtText = _lastBuilder?.lastBuiltCleanText ?? '';
    if (builtText.isEmpty) {
      return null;
    }

    final range = HighlightTextMatcher.findRange(
      selectedText,
      builtText,
      preferredStart: _tappedParagraphEnd > _tappedParagraphStart
          ? _tappedParagraphStart
          : null,
      preferredEnd: _tappedParagraphEnd > _tappedParagraphStart
          ? _tappedParagraphEnd
          : null,
    );
    if (range == null) {
      return null;
    }

    final pageKey = HighlightModel.makeParagraphKey(builtText);
    final highlights = HighlightStorage.getParagraphHighlights(
      widget.bookId,
      widget.chapterIndex,
      pageKey,
    );

    for (final highlight in highlights) {
      if (HighlightTextMatcher.rangesOverlap(
        range.$1,
        range.$2,
        highlight.startIndex,
        highlight.endIndex,
      )) {
        return highlight;
      }
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    // Section title page — centered title, no content
    if (widget.pageHtml.isEmpty && widget.chapterTitle.isNotEmpty) {
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapUp: (details) {
          if (details.kind != PointerDeviceKind.mouse) {
            widget.onTextTap();
          }
        },
        child: Container(
          color: widget.backgroundColor,
          child: Center(
            child: Text(
              widget.chapterTitle,
              textAlign: TextAlign.center,
              style: (widget.style).copyWith(
                fontSize: (widget.style.fontSize ?? 17) * 1.8,
                fontWeight: FontWeight.bold,
                height: 1.4,
              ),
            ),
          ),
        ),
      );
    }

    final pageTextDirection = RTLHelper.getTextDirection(widget.pageHtml);
    final contentWidgets = _buildContent();

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => _tapDownPos = e.position,
      onPointerUp: (e) {
        // Only trigger on simple taps (not drags/selections)
        if (e.kind != PointerDeviceKind.mouse &&
            _tapDownPos != null &&
            (e.position - _tapDownPos!).distance < 5) {
          widget.onTextTap();
        }
        _tapDownPos = null;
      },
      child: SelectionArea(
        onSelectionChanged: (content) {
          _lastSelectedText = content?.plainText ?? '';
          _selectedHighlight = _lastSelectedText.isEmpty
              ? null
              : _findSelectedHighlight(_lastSelectedText);
        },
        contextMenuBuilder: (context, selectableRegionState) {
          final selectedHighlight =
              _selectedHighlight ?? _findSelectedHighlight(_lastSelectedText);

          return _PageToolbar(
            anchor: selectableRegionState.contextMenuAnchors,
            copySelectedTextLabel: widget.copySelectedTextLabel,
            selectAllTextLabel: widget.selectAllTextLabel,
            removeHighlightLabel: widget.removeHighlightLabel,
            onCopy: () {
              selectableRegionState
                  .copySelection(SelectionChangedCause.toolbar);
            },
            onSelectAll: () {
              selectableRegionState.selectAll(SelectionChangedCause.toolbar);
            },
            onColorSelected: (color) {
              _addHighlight(_lastSelectedText, color);
            },
            onRemoveHighlight: selectedHighlight == null
                ? null
                : () {
                    HighlightStorage.removeHighlight(selectedHighlight.id);
                    _selectedHighlight = null;
                    flip_cache.imageData.clear();
                    if (mounted) setState(() {});
                    FocusManager.instance.primaryFocus?.unfocus();
                  },
          );
        },
        child: Container(
          color: widget.backgroundColor,
          child: FadingEdgeScrollView.fromSingleChildScrollView(
            gradientFractionOnEnd: 0.2,
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              child: Padding(
                padding: EdgeInsets.only(
                    bottom: 40.h, top: 60.h, left: 20.w, right: 20.w),
                child: DefaultTextStyle(
                  style: widget.style.copyWith(height: 1.4),
                  child: Directionality(
                    textDirection: pageTextDirection,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: contentWidgets,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Positions the custom Android toolbar relative to the selection anchors.
class _PageToolbarLayoutDelegate extends SingleChildLayoutDelegate {
  const _PageToolbarLayoutDelegate({
    required this.anchor,
    required this.topPadding,
    required this.bottomPadding,
  });

  final TextSelectionToolbarAnchors anchor;
  final double topPadding;
  final double bottomPadding;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final maxWidth = constraints.maxWidth - 16;
    final maxHeight = constraints.maxHeight - topPadding - bottomPadding - 16;

    return BoxConstraints(
      maxWidth: maxWidth > 0 ? maxWidth : 0,
      maxHeight: maxHeight > 0 ? maxHeight : 0,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final minLeft = 8.0;
    final maxLeft = size.width - childSize.width - 8;
    final left = (anchor.primaryAnchor.dx - childSize.width / 2)
        .clamp(minLeft, maxLeft >= minLeft ? maxLeft : minLeft)
        .toDouble();

    final minTop = topPadding + 8;
    final maxTop = size.height - bottomPadding - childSize.height - 8;
    final boundedMaxTop = maxTop >= minTop ? maxTop : minTop;

    final above = anchor.primaryAnchor.dy - childSize.height - 8;
    final below = (anchor.secondaryAnchor ?? anchor.primaryAnchor).dy + 8;
    final preferredTop = above >= minTop ? above : below;

    final top = preferredTop.clamp(minTop, boundedMaxTop).toDouble();

    return Offset(left, top);
  }

  @override
  bool shouldRelayout(_PageToolbarLayoutDelegate oldDelegate) {
    return anchor.primaryAnchor != oldDelegate.anchor.primaryAnchor ||
        anchor.secondaryAnchor != oldDelegate.anchor.secondaryAnchor ||
        topPadding != oldDelegate.topPadding ||
        bottomPadding != oldDelegate.bottomPadding;
  }
}

/// Page-level toolbar with highlight colors + copy + select all.
class _PageToolbar extends StatelessWidget {
  final TextSelectionToolbarAnchors anchor;
  final String copySelectedTextLabel;
  final String selectAllTextLabel;
  final String removeHighlightLabel;
  final VoidCallback onCopy;
  final VoidCallback onSelectAll;
  final void Function(Color) onColorSelected;
  final VoidCallback? onRemoveHighlight;

  const _PageToolbar({
    required this.anchor,
    required this.copySelectedTextLabel,
    required this.selectAllTextLabel,
    required this.removeHighlightLabel,
    required this.onCopy,
    required this.onSelectAll,
    required this.onColorSelected,
    this.onRemoveHighlight,
  });

  @override
  Widget build(BuildContext context) {
    final platform = defaultTargetPlatform;
    final isAndroid = platform == TargetPlatform.android;
    final isLinux = platform == TargetPlatform.linux;
    final colorScheme = Theme.of(context).colorScheme;
    final iconColor = colorScheme.onSurface;

    Widget actionButton({
      required IconData icon,
      required String label,
      required VoidCallback onTap,
    }) {
      final button = IconButton(
        onPressed: onTap,
        tooltip: isLinux ? null : label,
        icon: Icon(icon, size: 20),
        color: iconColor,
        visualDensity: VisualDensity.compact,
      );

      return button;
    }

    final toolbarContent = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 0,
            runSpacing: 6,
            children: [
              ...highlightColors.map(
                (color) => GestureDetector(
                  onTap: () => onColorSelected(color),
                  child: Container(
                    width: 26,
                    height: 26,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colorScheme.outline,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              actionButton(
                icon: Icons.copy,
                label: copySelectedTextLabel,
                onTap: onCopy,
              ),
              actionButton(
                icon: Icons.select_all,
                label: selectAllTextLabel,
                onTap: onSelectAll,
              ),
              if (onRemoveHighlight != null)
                actionButton(
                  icon: Icons.highlight_remove,
                  label: removeHighlightLabel,
                  onTap: onRemoveHighlight!,
                ),
            ],
          ),
        ],
      ),
    );

    if (isAndroid) {
      final padding = MediaQuery.paddingOf(context);

      return CustomSingleChildLayout(
        delegate: _PageToolbarLayoutDelegate(
          anchor: anchor,
          topPadding: padding.top,
          bottomPadding: padding.bottom,
        ),
        child: Material(
          elevation: 6,
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: toolbarContent,
        ),
      );
    }

    return AdaptiveTextSelectionToolbar(
      anchors: anchor,
      children: [toolbarContent],
    );
  }
}
