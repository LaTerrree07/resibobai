import 'package:flutter/material.dart';

/// Root application widget. Minimal foundation shell; theme and navigation
/// are added in M02 and M03.
class ResiboBaiApp extends StatelessWidget {
  const ResiboBaiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ResiboBai',
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: Text(
              'ResiboBai',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
        ),
      ),
    );
  }
}
