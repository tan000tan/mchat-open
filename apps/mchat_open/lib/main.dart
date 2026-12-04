import 'package:flutter/material.dart';

import 'pages/chat_page.dart';
import 'state/open_chat_controller.dart';
import 'theme/open_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MChatOpenApp());
}

class MChatOpenApp extends StatefulWidget {
  const MChatOpenApp({
    super.key,
    this.controller,
  });

  final OpenChatController? controller;

  @override
  State<MChatOpenApp> createState() => _MChatOpenAppState();
}

class _MChatOpenAppState extends State<MChatOpenApp> {
  late final OpenChatController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? OpenChatController();
    _controller.initialize();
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
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'MChat Open',
          debugShowCheckedModeBanner: false,
          theme: OpenTheme.light(),
          darkTheme: OpenTheme.dark(),
          themeMode: _controller.config.themeMode,
          home: ChatPage(controller: _controller),
        );
      },
    );
  }
}
