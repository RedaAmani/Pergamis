int responsiveGridColumnCount(double width) {
  const horizontalPadding = 16.0;
  const spacing = 16.0;
  const minTileWidth = 150.0;

  final availableWidth = width - horizontalPadding * 2;
  final count = ((availableWidth + spacing) / (minTileWidth + spacing)).floor();

  return count.clamp(3, 11).toInt();
}
