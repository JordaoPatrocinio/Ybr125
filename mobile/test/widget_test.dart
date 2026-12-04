import 'package:flutter_test/flutter_test.dart';
import 'package:ybr125/main.dart';

void main() {
  testWidgets('App inicializa sem erros', (WidgetTester tester) async {
    await tester.pumpWidget(const YbrApp());
    expect(find.text('YBR125'), findsOneWidget);
  });
}
