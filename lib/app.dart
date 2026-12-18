import 'package:flutter/material.dart';

import 'screens/home_shell.dart';
import 'theme/phantom_theme.dart';

class PhantomLabApp extends StatelessWidget {
  const PhantomLabApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PHANTOM',
      debugShowCheckedModeBanner: false,
      theme: buildPhantomTheme(),
      home: const HomeShell(),
    );
  }
}
