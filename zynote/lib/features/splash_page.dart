import 'package:flutter/material.dart';

import '../core/constants.dart';

class SplashPage extends StatelessWidget {
  final String? message;

  const SplashPage({super.key, this.message});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/images/zy_logo_sm.png', width: 88, height: 88),
            const SizedBox(height: 16),
            const Text(
              'ZyNote',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            if (message != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              )
            else if (AppConfig.hasSupabaseConfig)
              const CircularProgressIndicator()
            else
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  'ZyNote is not configured.\n\n'
                  'Pass SUPABASE_URL and SUPABASE_ANON_KEY via --dart-define.',
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
