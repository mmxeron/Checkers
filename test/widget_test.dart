import 'package:flutter_test/flutter_test.dart';
import 'package:offline_checkers/main.dart';
import 'package:offline_checkers/widgets/board_widget.dart';

void main() {
  testWidgets(
      'Home screen defaults to Myanmar mode and navigates to VS Bot game',
      (WidgetTester tester) async {
    await tester.pumpWidget(const OfflineCheckersApp());
    await tester.pumpAndSettle();

    expect(find.text('Checkers'), findsOneWidget);
    expect(find.text('Myanmar (ကျားကွက်)'), findsOneWidget);
    expect(find.text('International'), findsOneWidget);
    expect(find.text('VS Bot'), findsOneWidget);
    expect(find.text('2 Players'), findsOneWidget);

    await tester.tap(find.text('Hard'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Play vs Bot'));
    await tester.pumpAndSettle();

    expect(find.text('VS Bot (Hard)'), findsOneWidget);
    expect(find.text('Myanmar (ကျားကွက်)'), findsOneWidget);
    expect(find.text("Red's Turn"), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    expect(find.text('Hint'), findsOneWidget);
    expect(find.byType(BoardWidget), findsOneWidget);
    expect(find.text('Pieces: 12'), findsNWidgets(2));
  });

  testWidgets('Home screen switches to International mode and launches 2 Players',
      (WidgetTester tester) async {
    await tester.pumpWidget(const OfflineCheckersApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('International'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Start 2-Player Match'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start 2-Player Match'));
    await tester.pumpAndSettle();

    expect(find.text('2 Players'), findsOneWidget);
    expect(find.text('International'), findsOneWidget);
    expect(find.text("Red's Turn"), findsOneWidget);
    expect(find.text('Draw'), findsOneWidget);
    expect(find.byType(BoardWidget), findsOneWidget);
  });
}
