import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/widgets/startup_error_app.dart';

void main() {
  testWidgets('explains a failed start and offers another try', (tester) async {
    var retries = 0;
    await tester.pumpWidget(StartupErrorApp(onRetry: () => retries++));
    expect(find.text('The app could not start'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retries, 1);
  });
}
