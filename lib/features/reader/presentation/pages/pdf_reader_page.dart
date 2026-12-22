import 'dart:math' as math;

import 'package:calibre_web_companion/features/reader/data/bookmark_store.dart';
import 'package:calibre_web_companion/features/reader/presentation/widgets/page_reader_chrome.dart';
import 'package:calibre_web_companion/l10n/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfx/pdfx.dart';

class PdfReaderPage extends StatefulWidget {
  final Uint8List bytes;
  final String title;
  final int initialPage;
  final void Function(int page, int pageCount) onPageChanged;
  final BookmarkStore? bookmarkStore;

  const PdfReaderPage({
    super.key,
    required this.bytes,
    required this.title,
    required this.initialPage,
    required this.onPageChanged,
    this.bookmarkStore,
  });

  @override
  State<PdfReaderPage> createState() => _PdfReaderPageState();
}

class _PdfReaderPageState extends State<PdfReaderPage> {
  late final PdfController _controller;
  late int _page = widget.initialPage;
  int _pageCount = 0;
  bool _chromeVisible = true;
  Object? _error;

  final Map<int, PhotoViewController> _pageControllers = {};
  final Map<int, Size> _pageImageSizes = {};
  double _documentZoomFactor = 0.8;
  int _pageLayoutGeneration = 0;
  Size? _viewportSize;

  @override
  void initState() {
    super.initState();
    _controller = PdfController(
      document: PdfDocument.openData(widget.bytes),
      initialPage: widget.initialPage + 1,
    );
  }

  @override
  void dispose() {
    for (final pageController in _pageControllers.values) {
      pageController.dispose();
    }
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    if (_pageCount == 0) return;
    _controller.jumpToPage(page.clamp(0, _pageCount - 1) + 1);
  }

  void _scheduleWidthFit(int index) {
    if (!mounted) return;

    final generation = ++_pageLayoutGeneration;

    void applyPageLayout(int remainingAttempts) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || generation != _pageLayoutGeneration || index != _page) {
          return;
        }

        final viewport = _viewportSize;
        final imageSize = _pageImageSizes[index];
        final pageController = _pageControllers[index];

        if (viewport == null ||
            imageSize == null ||
            pageController == null ||
            viewport.width <= 0 ||
            viewport.height <= 0) {
          if (remainingAttempts > 0) {
            applyPageLayout(remainingAttempts - 1);
          }
          return;
        }

        // Appliquer le facteur de zoom commun au document.
        final scale = (viewport.width / imageSize.width) * _documentZoomFactor;

        // Positionner le haut de la page en haut de la zone visible.
        final maxOffset = math.max(
          0.0,
          (imageSize.height * scale - viewport.height) / 2,
        );

        // Modifier l'échelle et la position dans une seule mise à jour.
        pageController.updateMultiple(
          scale: scale,
          position: Offset(0, maxOffset),
        );

        // Laisser PhotoView terminer son initialisation avant de considérer
        // la mise en page comme stabilisée.
        if (remainingAttempts > 0) {
          applyPageLayout(remainingAttempts - 1);
        }
      });
    }

    applyPageLayout(3);
  }

  PhotoViewGalleryPageOptions _buildPdfPage(
    BuildContext context,
    Future<PdfPageImage> pageImage,
    int index,
    PdfDocument document,
  ) {
    final pageController = _pageControllers.putIfAbsent(
      index,
      PhotoViewController.new,
    );

    pageImage
        .then<void>((image) {
          if (!mounted || _pageImageSizes.containsKey(index)) return;

          final width = image.width;
          final height = image.height;

          if (width == null || height == null || width <= 0 || height <= 0) {
            return;
          }

          _pageImageSizes[index] = Size(width.toDouble(), height.toDouble());

          // Ne programmer le réglage que pour la page actuellement affichée.
          if (index == _page) {
            _scheduleWidthFit(index);
          }
        })
        .catchError((Object error) {
          debugPrint('PDF page image initialization failed: $error');
        });

    return PhotoViewGalleryPageOptions(
      imageProvider: PdfPageImageProvider(pageImage, index, document.id),
      controller: pageController,
      minScale: PhotoViewComputedScale.contained * 0.1,
      maxScale: PhotoViewComputedScale.covered * 5,
      initialScale: PhotoViewComputedScale.contained,
      heroAttributes: PhotoViewHeroAttributes(tag: '${document.id}-$index'),
    );
  }

  void _scrollCurrentPage(double delta) {
    final viewport = _viewportSize;
    final imageSize = _pageImageSizes[_page];
    final pageController = _pageControllers[_page];

    if (viewport == null || imageSize == null || pageController == null) {
      return;
    }

    final scale = pageController.scale ?? viewport.width / imageSize.width;
    final maxOffset = math.max(
      0.0,
      (imageSize.height * scale - viewport.height) / 2,
    );

    final nextY =
        (pageController.position.dy - delta)
            .clamp(-maxOffset, maxOffset)
            .toDouble();

    pageController.position = Offset(pageController.position.dx, nextY);
  }

  void _changeDocumentZoom(double factor) {
    final viewport = _viewportSize;
    final imageSize = _pageImageSizes[_page];
    final pageController = _pageControllers[_page];

    if (viewport == null || imageSize == null || pageController == null) {
      return;
    }

    _documentZoomFactor =
        (_documentZoomFactor * factor).clamp(0.5, 5.0).toDouble();

    final widthFitScale = viewport.width / imageSize.width;

    pageController.position = Offset.zero;
    pageController.scale = widthFitScale * _documentZoomFactor;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    // Zoom avant avec + ou le pavé numérique.
    if (event.character == '+' ||
        event.logicalKey == LogicalKeyboardKey.numpadAdd ||
        (event.logicalKey == LogicalKeyboardKey.equal &&
            HardwareKeyboard.instance.isShiftPressed)) {
      _changeDocumentZoom(1.1);
      return KeyEventResult.handled;
    }

    // Zoom arrière avec - ou le pavé numérique.
    if (event.character == '-' ||
        event.logicalKey == LogicalKeyboardKey.minus ||
        event.logicalKey == LogicalKeyboardKey.numpadSubtract) {
      _changeDocumentZoom(1 / 1.1);
      return KeyEventResult.handled;
    }

    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
        _goTo(_page - 1);
        return KeyEventResult.handled;

      case LogicalKeyboardKey.arrowRight:
        _goTo(_page + 1);
        return KeyEventResult.handled;

      case LogicalKeyboardKey.arrowUp:
        _scrollCurrentPage(-80);
        return KeyEventResult.handled;

      case LogicalKeyboardKey.arrowDown:
        _scrollCurrentPage(80);
        return KeyEventResult.handled;

      default:
        return KeyEventResult.ignored;
    }
  }

  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;

    GestureBinding.instance.pointerSignalResolver.register(event, (
      resolvedEvent,
    ) {
      if (resolvedEvent is! PointerScrollEvent) return;

      final viewport = _viewportSize;
      final imageSize = _pageImageSizes[_page];
      final pageController = _pageControllers[_page];

      if (viewport == null || imageSize == null || pageController == null) {
        return;
      }

      final delta = resolvedEvent.scrollDelta.dy;
      if (delta == 0) return;

      if (HardwareKeyboard.instance.isControlPressed) {
        // Ctrl + wheel: zoom around the center of the page.
        final factor = delta < 0 ? 1.1 : 1 / 1.1;

        _documentZoomFactor =
            (_documentZoomFactor * factor).clamp(0.5, 5.0).toDouble();

        final widthFitScale = viewport.width / imageSize.width;

        pageController.position = Offset.zero;
        pageController.scale = widthFitScale * _documentZoomFactor;
      } else {
        // Wheel: vertical movement inside the current page only.
        _scrollCurrentPage(delta);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context)!;

    return PageReaderChrome(
      title: widget.title,
      bookmarkStore: widget.bookmarkStore,
      page: _page,
      pageCount: _pageCount,
      visible: _chromeVisible || _error != null,
      onSeek: _goTo,
      onPrevious: () => _goTo(_page - 1),
      onNext: () => _goTo(_page + 1),
      onToggleChrome: () => setState(() => _chromeVisible = !_chromeVisible),
      child:
          _error != null
              ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    '${localizations.errorOpeningBookInInternalReader} $_error',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
              )
              : LayoutBuilder(
                builder: (context, constraints) {
                  _viewportSize = constraints.biggest;

                  return Focus(
                    autofocus: true,
                    descendantsAreFocusable: false,
                    onKeyEvent: _handleKeyEvent,
                    child: Listener(
                      onPointerSignal: _handlePointerSignal,
                      child: PdfView(
                        controller: _controller,
                        backgroundDecoration: const BoxDecoration(
                          color: Colors.black,
                        ),
                        builders: PdfViewBuilders<DefaultBuilderOptions>(
                          options: const DefaultBuilderOptions(),
                          pageBuilder: _buildPdfPage,
                        ),
                        onDocumentLoaded: (document) {
                          setState(() => _pageCount = document.pagesCount);
                          widget.onPageChanged(_page, document.pagesCount);
                        },
                        onDocumentError: (error) {
                          setState(() => _error = error);
                        },
                        onPageChanged: (page) {
                          final newPage = page - 1;
                          setState(() => _page = newPage);
                          _scheduleWidthFit(newPage);

                          if (_pageCount > 0) {
                            widget.onPageChanged(newPage, _pageCount);
                          }
                        },
                      ),
                    ),
                  );
                },
              ),
    );
  }
}
