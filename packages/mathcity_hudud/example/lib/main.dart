// Compatible with Flutter releases that predate material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:mathcity_hudud/mathcity_hudud.dart';

void main() => runApp(const HududDemo());

class HududDemo extends StatelessWidget {
  const HududDemo({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            useMaterial3: true,
            fontFamily: 'packages/mathcity_hudud/Manrope',
            colorScheme:
                ColorScheme.fromSeed(seedColor: const Color(0xff6843e9))),
        home: const _DemoPage(),
      );
}

class _DemoPage extends StatefulWidget {
  const _DemoPage();
  @override
  State<_DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<_DemoPage> {
  final session = HududSession();

  @override
  void dispose() {
    session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xfff8f8ff),
        body: SafeArea(
            child: Center(
                child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 450),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Profil',
                        style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 20),
                    HududProfileTile(session: session),
                    const SizedBox(height: 14),
                    const Text(
                        'Tanlov faqat shu seansda saqlanadi. Ilova yopilganda u o‘chadi.'),
                  ])),
        ))),
      );
}
