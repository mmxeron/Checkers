import 'package:flutter_test/flutter_test.dart';
import 'package:offline_checkers/main.dart';
import 'package:offline_checkers/widgets/board_widget.dart';

void main() {
  testWidgets('Home screen renders modes and navigates to VS Bot game',
      (WidgetTester tester) async {
    await tester.pumpWidget(const OfflineCheckersApp());

    expect(find.text('Checkers'), findsOneWidget);
    expect(find.text('VS Bot'), findsOneWidget);
    expect(find.text('2 Players'), findsOneWidget);
    expect(find.text('Easy'), findsOneWidget);
    expect(find.text('Medium'), findsOneWidget);
    expect(find.text('Hard'), findsOneWidget);

    await tester.tap(find.text('Hard'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Play vs Bot'));
    await tester.pumpAndSettle();

    expect(find.text('VS Bot (Hard)'), findsOneWidget);
    expect(find.text("Red's Turn"), findsOneWidget);
    expect(find.byType(BoardWidget), findsOneWidget);
    expect(find.text('Pieces: 12'), findsNWidgets(2));
  });

  testWidgets('Home screen navigates to 2 Players mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(const OfflineCheckersApp());

    await tester.tap(find.text('Start 2-Player Match'));
    await tester.pumpAndSettle();

    expect(find.text('2 Players'), findsOneWidget);
    expect(find.text("Red's Turn"), findsOneWidget);
    expect(find.byType(BoardWidget), findsOneWidget);
  });
}
