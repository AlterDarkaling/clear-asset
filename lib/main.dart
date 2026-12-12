import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const ClearAssetApp());
}

class ClearAssetApp extends StatelessWidget {
  const ClearAssetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: '净界',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Text('净界 ClearAsset'),
        ),
      ),
    );
  }
}
