import 'package:flutter_test/flutter_test.dart';
import 'package:wol/widgets/toast_overlay.dart';

void main() {
  testWidgets('manual dismissal cancels the toast timer', (tester) async {
    final controller = ToastController();
    addTearDown(controller.dispose);

    controller.success('Saved', duration: const Duration(seconds: 5));
    final toastId = controller.toasts.single.id;
    controller.dismiss(toastId);

    await tester.pump(const Duration(seconds: 6));
    expect(controller.toasts, isEmpty);
  });

  testWidgets('toast is automatically dismissed after its duration', (
    tester,
  ) async {
    final controller = ToastController();
    addTearDown(controller.dispose);

    controller.info('Scanning', duration: const Duration(seconds: 2));
    expect(controller.toasts, hasLength(1));

    await tester.pump(const Duration(seconds: 2));
    expect(controller.toasts, isEmpty);
  });

  testWidgets('disposing the controller cancels outstanding timers', (
    tester,
  ) async {
    final controller = ToastController();
    controller.error('Failed', duration: const Duration(seconds: 5));

    controller.dispose();
    await tester.pump(const Duration(seconds: 6));
    expect(tester.takeException(), isNull);
  });
}
