import 'package:calibre_web_companion/shared/utils/responsive_grid.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('responsiveGridColumnCount', () {
    test('keeps at least three columns', () {
      expect(responsiveGridColumnCount(300), 3);
      expect(responsiveGridColumnCount(600), 3);
    });

    test('increases the column count with available width', () {
      expect(responsiveGridColumnCount(680), 4);
    });

    test('limits the grid to eleven columns', () {
      expect(responsiveGridColumnCount(1920), 11);
      expect(responsiveGridColumnCount(2560), 11);
    });
  });
}
