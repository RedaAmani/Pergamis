import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'builders/builder.dart';

//ignore: must_be_immutable
class PageFlipWidget extends StatefulWidget {
  PageFlipWidget(
      {Key? key,
      this.duration = const Duration(milliseconds: 450),
      this.cutoffForward = 0.8,
      this.cutoffPrevious = 0.1,
      this.backgroundColor = Colors.white,
      required this.children,
      this.initialIndex = 0,
      this.lastPage,
      this.isRightSwipe = false,
      required this.onPageFlip,
      this.onTap})
      : assert(initialIndex < children.length,
            'initialIndex cannot be greater than children length'),
        super(key: key);

  final Color backgroundColor;
  final List<Widget> children;
  final Duration duration;
  final int initialIndex;
  final Widget? lastPage;
  final double cutoffForward;
  final double cutoffPrevious;
  final bool isRightSwipe;

  /// Called on page flip. [pageIndex] is the new page, [isForward] is swipe direction.
  Function(int pageIndex, {bool? isForward}) onPageFlip;
  final VoidCallback? onTap;

  @override
  PageFlipWidgetState createState() => PageFlipWidgetState();
}

class PageFlipWidgetState extends State<PageFlipWidget>
    with TickerProviderStateMixin {
  int pageNumber = 0;
  List<Widget> pages = [];
  final List<AnimationController> _controllers = [];
  bool? _isForward;
  bool _isNavigating = false;
  Offset? _mouseTapDown;

  @override
  void didUpdateWidget(PageFlipWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // When children change (new chapter loaded), fully reset
    if (widget.children.length != oldWidget.children.length ||
        !identical(widget.children, oldWidget.children)) {
      // Dispose old controllers
      for (var c in _controllers) {
        c.dispose();
      }
      // Reset all state
      imageData = {};
      currentPage = ValueNotifier(-1);
      currentWidget = ValueNotifier(Container());
      currentPageIndex = ValueNotifier(0);
      pageNumber = 0;
      _isForward = null;
      // Rebuild with new children — NOT isRefresh (which uses old pageNumber)
      _setUp();
      setState(() {});
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_handleEarlyKeyEvent);
    for (var c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_handleEarlyKeyEvent);
    imageData = {};
    currentPage = ValueNotifier(-1);
    currentWidget = ValueNotifier(Container());
    currentPageIndex = ValueNotifier(0);
    _setUp();
  }

  void _setUp({bool isRefresh = false}) {
    _controllers.clear();
    pages.clear();
    if (widget.lastPage != null) {
      widget.children.add(widget.lastPage!);
    }
    for (var i = 0; i < widget.children.length; i++) {
      final controller = AnimationController(
        value: 1,
        duration: widget.duration,
        vsync: this,
      );
      _controllers.add(controller);
      final child = PageFlipBuilder(
        amount: controller,
        backgroundColor: widget.backgroundColor,
        isRightSwipe: widget.isRightSwipe,
        pageIndex: i,
        key: Key('item$i'),
        child: widget.children[i],
      );
      pages.add(child);
    }
    pages = pages.reversed.toList();
    if (isRefresh) {
      goToPage(pageNumber);
    } else {
      pageNumber = widget.initialIndex;
      lastPageLoad = pages.length < 3 ? 0 : 3;
    }
    if (widget.initialIndex != 0) {
      // currentPage = ValueNotifier(widget.initialIndex);
      currentWidget = ValueNotifier(pages[pageNumber]);
      currentPageIndex = ValueNotifier(widget.initialIndex);
    }
  }

  bool get _isLastPage => (pages.length - 1) == pageNumber;

  int lastPageLoad = 0;

  bool get _isFirstPage => pageNumber == 0;

  void _turnPage(DragUpdateDetails details, BoxConstraints dimens) {
    // if ((_isLastPage) || !isFlipForward.value) return;
    currentPage.value = pageNumber;

    currentWidget.value = Container();
    final ratio = details.delta.dx / dimens.maxWidth;
    if (_isForward == null) {
      if (widget.isRightSwipe
          ? details.delta.dx < 0.0
          : details.delta.dx > 0.0) {
        _isForward = false;
      } else if (widget.isRightSwipe
          ? details.delta.dx > 0.2
          : details.delta.dx < -0.2) {
        _isForward = true;
      } else {
        _isForward = null;
      }
    }

    if (_isForward == true || pageNumber == 0) {
      final pageLength = pages.length;
      final pageSize = widget.lastPage != null ? pageLength : pageLength - 1;
      if (pageNumber != pageSize && !_isLastPage) {
        widget.isRightSwipe
            ? _controllers[pageNumber].value -= ratio
            : _controllers[pageNumber].value += ratio;
      }
    }
  }

  Future _onDragFinish() async {
    if (_isForward != null) {
      if (_isForward == true) {
        if (!_isLastPage &&
            _controllers[pageNumber].value <= (widget.cutoffForward + 0.15)) {
          await nextPage();
          widget.onPageFlip(pageNumber, isForward: true);
        } else {
          if (!_isLastPage) {
            await _controllers[pageNumber].forward();
          }
          widget.onPageFlip(pageNumber, isForward: true);
        }
      } else {
        if (!_isFirstPage &&
            _controllers[pageNumber - 1].value >= widget.cutoffPrevious) {
          await previousPage();
          widget.onPageFlip(pageNumber, isForward: false);
        } else {
          if (_isFirstPage) {
            await _controllers[pageNumber].forward();
          } else {
            await _controllers[pageNumber - 1].reverse();
            if (!_isFirstPage) {
              await previousPage();
            }
          }
          widget.onPageFlip(pageNumber, isForward: false);
        }
      }
    }

    _isForward = null;
    currentPage.value = -1;
  }

  Future<void> _navigateForward() async {
    if (!mounted || _isNavigating) return;
    _isNavigating = true;
    try {
      if (!_isLastPage) {
        currentPage.value = pageNumber;
        currentWidget.value = Container();
        try {
          await nextPage();
        } finally {
          if (mounted) currentPage.value = -1;
        }
      }
      if (mounted) widget.onPageFlip(pageNumber, isForward: true);
    } finally {
      _isNavigating = false;
    }
  }

  Future<void> _navigateBackward() async {
    if (!mounted || _isNavigating) return;
    _isNavigating = true;
    try {
      if (!_isFirstPage) {
        currentPage.value = pageNumber;
        currentWidget.value = Container();
        try {
          await previousPage();
        } finally {
          if (mounted) currentPage.value = -1;
        }
      }
      if (mounted) widget.onPageFlip(pageNumber, isForward: false);
    } finally {
      _isNavigating = false;
    }
  }

  KeyEventResult _handleEarlyKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.pageDown ||
        key == LogicalKeyboardKey.space) {
      _navigateForward();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.pageUp ||
        key == LogicalKeyboardKey.backspace) {
      _navigateBackward();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _handleMouseTap(Offset position, BoxConstraints dimens) {
    final width = dimens.maxWidth;
    if (width <= 0) return;

    if (position.dx <= width * 0.2) {
      _navigateBackward();
    } else if (position.dx >= width * 0.8) {
      _navigateForward();
    } else {
      widget.onTap?.call();
    }
  }

  Future nextPage() async {
    await _controllers[pageNumber].reverse();
    if (mounted) {
      setState(() {
        pageNumber++;
      });
    }

    if (pageNumber < pages.length) {
      currentPageIndex.value = pageNumber;
      currentWidget.value = pages[pageNumber];
    }

    if (_isLastPage) {
      currentPageIndex.value = pageNumber;
      currentWidget.value = pages[pageNumber];
      return;
    }
  }

  Future previousPage() async {
    await _controllers[pageNumber - 1].forward();
    if (mounted) {
      setState(() {
        pageNumber--;
      });
    }
    currentPageIndex.value = pageNumber;
    currentWidget.value = pages[pageNumber];
    imageData[pageNumber] = null;
  }

  Future goToPage(int index) async {
    if (mounted) {
      setState(() {
        pageNumber = index;
      });
    }
    for (var i = 0; i < _controllers.length; i++) {
      if (i == index) {
        _controllers[i].forward();
      } else if (i < index) {
        _controllers[i].reverse();
      } else {
        if (_controllers[i].status == AnimationStatus.reverse) {
          _controllers[i].value = 1;
        }
      }
    }

    currentPageIndex.value = pageNumber;
    currentWidget.value = pages[pageNumber];
    currentPage.value = pageNumber;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, dimens) => Listener(
        onPointerDown: (event) {
          if (event.kind == PointerDeviceKind.mouse && event.buttons == 1) {
            _mouseTapDown = event.localPosition;
          } else {
            _mouseTapDown = null;
          }
        },
        onPointerUp: (event) {
          if (event.kind != PointerDeviceKind.mouse) return;
          final down = _mouseTapDown;
          _mouseTapDown = null;
          if (down != null && (event.localPosition - down).distance < 5) {
            _handleMouseTap(event.localPosition, dimens);
          }
        },
        onPointerCancel: (_) => _mouseTapDown = null,
        child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanDown: (details) {},
            onPanEnd: (details) {},
            onTapCancel: () {},
            onHorizontalDragCancel: () => _isForward = null,
            onHorizontalDragUpdate: (details) => _turnPage(details, dimens),
            onHorizontalDragEnd: (details) => _onDragFinish(),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                if (widget.lastPage != null) ...[
                  widget.lastPage!,
                ],
                if (pages.isNotEmpty)
                  ...pages
                else ...[const SizedBox.shrink()],
              ],
            ),
        ),
      ),
    );
  }
}
