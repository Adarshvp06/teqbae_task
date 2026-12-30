import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:teqbae_task/core/routes/route_names.dart';

class AuthenticationScreen extends ConsumerWidget {
  const AuthenticationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Authentication Screen'),
            ElevatedButton(
              onPressed: () {
                context.goNamed(RouteNames.home);
              },
              child: const Text('Login'),
            ),
          ],
        ),
      ),
    );
  }
}
