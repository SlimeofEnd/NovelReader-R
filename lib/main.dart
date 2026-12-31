import 'package:flutter/material.dart';

import 'state/app_controller.dart';
import 'theme/app_theme.dart';
import 'ui/home_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NovelReaderApp());
}

class NovelReaderApp extends StatefulWidget {
  const NovelReaderApp({super.key, this.controller});

  final AppController? controller;

  @override
  State<NovelReaderApp> createState() => _NovelReaderAppState();
}

class _NovelReaderAppState extends State<NovelReaderApp> {
  late final AppController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      _controller = AppController();
      _ownsController = true;
    }
    if (!_controller.initialized) {
      _controller.init();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final systemBrightness =
            WidgetsBinding.instance.platformDispatcher.platformBrightness;
        final palette = ReaderThemePalette.resolve(
          _controller.settings,
          systemBrightness: systemBrightness,
        );
        return MaterialApp(
          title: 'NovelReader-R',
          debugShowCheckedModeBanner: false,
          theme: palette.toThemeData(),
          home: _controller.initialized
              ? HomeShell(controller: _controller)
              : Scaffold(
                  backgroundColor: palette.background,
                  body: const Center(child: CircularProgressIndicator()),
                ),
        );
      },
    );
  }
}
