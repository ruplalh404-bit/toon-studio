import 'package:flutter/material.dart';

void main() {
  runApp(const MyToonStudioApp());
}

class MyToonStudioApp extends StatelessWidget {
  const MyToonStudioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'My Toon Studio',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: Scaffold(
        appBar: AppBar(title: const Text('My Toon Studio')),
        body: const Center(
          child: Text(
            'Ready for vivo V27',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}
