/// Fixed macro semantic asset categories for ClearAsset.
enum AssetCategory {
  liquid('liquid', '流动资金'),
  investment('investment', '投资理财'),
  liability('liability', '负债');

  const AssetCategory(this.storageValue, this.displayName);

  /// Stable string representation persisted to SQLite and JSON backups.
  final String storageValue;

  /// Human-readable Chinese label shown in UI sections and charts.
  final String displayName;

  /// Parses [value] from persistent storage into its [AssetCategory].
  ///
  /// Throws an [ArgumentError] if [value] does not match any known category.
  static AssetCategory fromStorage(String value) {
    for (final category in AssetCategory.values) {
      if (category.storageValue == value) {
        return category;
      }
    }
    throw ArgumentError.value(value, 'value', 'Unknown AssetCategory');
  }
}
