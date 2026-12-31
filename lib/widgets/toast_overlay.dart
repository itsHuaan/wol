import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum ToastType { success, error, info }

class ToastMessage {
  ToastMessage({required this.id, required this.message, required this.type});

  final int id;
  final String message;
  final ToastType type;
}

class ToastController extends ChangeNotifier {
  final List<ToastMessage> _toasts = [];
  final Map<int, Timer> _timers = {};
  int _nextId = 0;
  bool _disposed = false;

  List<ToastMessage> get toasts => List.unmodifiable(_toasts);

  void success(
    String message, {
    Duration duration = const Duration(seconds: 4),
  }) {
    _show(message, ToastType.success, duration: duration);
  }

  void error(String message, {Duration duration = const Duration(seconds: 5)}) {
    _show(message, ToastType.error, duration: duration);
  }

  void info(String message, {Duration duration = const Duration(seconds: 4)}) {
    _show(message, ToastType.info, duration: duration);
  }

  void _show(String message, ToastType type, {required Duration duration}) {
    if (_disposed) return;
    final toast = ToastMessage(id: ++_nextId, message: message, type: type);
    _toasts.add(toast);
    if (_toasts.length > 4) {
      final removed = _toasts.removeAt(0);
      _timers.remove(removed.id)?.cancel();
    }
    notifyListeners();

    _timers[toast.id] = Timer(duration, () {
      _timers.remove(toast.id);
      dismiss(toast.id);
    });
  }

  void dismiss(int id) {
    _timers.remove(id)?.cancel();
    final before = _toasts.length;
    _toasts.removeWhere((t) => t.id == id);
    if (_toasts.length != before) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    super.dispose();
  }
}

/// Floating toast overlay anchored to the top of the screen.
class ToastOverlay extends StatelessWidget {
  const ToastOverlay({
    super.key,
    required this.controller,
    required this.child,
  });

  final ToastController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < UiBreakpoints.tablet;

        return Stack(
          children: [
            child,
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final toasts = controller.toasts;
                if (toasts.isEmpty) return const SizedBox.shrink();

                return Positioned(
                  left: isNarrow ? 16 : null,
                  right: 16,
                  top: 16,
                  child: SafeArea(
                    child: Align(
                      alignment: isNarrow
                          ? Alignment.topCenter
                          : Alignment.topRight,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 380),
                        child: Column(
                          crossAxisAlignment: isNarrow
                              ? CrossAxisAlignment.center
                              : CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final toast in toasts) ...[
                              _ToastCard(
                                key: ValueKey(toast.id),
                                toast: toast,
                                onDismiss: () => controller.dismiss(toast.id),
                                announce: toast.id == toasts.last.id,
                              ),
                              const SizedBox(height: 8),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _ToastCard extends StatelessWidget {
  const _ToastCard({
    super.key,
    required this.toast,
    required this.onDismiss,
    required this.announce,
  });

  final ToastMessage toast;
  final VoidCallback onDismiss;
  final bool announce;

  @override
  Widget build(BuildContext context) {
    final colors = context.uiColors;
    final (icon, iconColor) = switch (toast.type) {
      ToastType.success => (Icons.check_circle_rounded, colors.success),
      ToastType.error => (Icons.error_rounded, colors.danger),
      ToastType.info => (Icons.info_rounded, colors.primary),
    };

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, -(1 - value) * 20),
            child: child,
          ),
        );
      },
      child: Semantics(
        container: true,
        liveRegion: announce,
        label: toast.message,
        button: true,
        onTap: onDismiss,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: GestureDetector(
            onTap: onDismiss,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(22),
                border: colors.isDark
                    ? Border.all(color: colors.border)
                    : Border.all(color: colors.divider),
                boxShadow: colors.floatingShadow,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 20, color: iconColor),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      toast.message,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: colors.textPrimary,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
