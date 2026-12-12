import 'package:clear_asset/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('boots MaterialApp cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(const ClearAssetApp());

    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.text('净界 ClearAsset'), findsOneWidget);
  });
}
