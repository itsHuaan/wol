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

/// Replicates react-hot-toast bottom-right styling from App.jsx.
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
    return Stack(
      children: [
        child,
        ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final toasts = controller.toasts;
            if (toasts.isEmpty) return const SizedBox.shrink();

            return Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: SafeArea(
                child: Align(
                  alignment: Alignment.bottomRight,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final toast in toasts) ...[
                          _ToastCard(
                            key: ValueKey(toast.id),
                            toast: toast,
                            onDismiss: () => controller.dismiss(toast.id),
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
  }
}

class _ToastCard extends StatelessWidget {
  const _ToastCard({super.key, required this.toast, required this.onDismiss});

  final ToastMessage toast;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final (icon, iconColor) = switch (toast.type) {
      ToastType.success => (Icons.check_circle, AppColors.phosphor),
      ToastType.error => (Icons.cancel, AppColors.alarm500),
      ToastType.info => (Icons.info, AppColors.busbar500),
    };

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 12),
            child: child,
          ),
        );
      },
      child: Material(
        color: Colors.transparent,
        child: GestureDetector(
          onTap: onDismiss,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.graphite850,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.graphite700),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: iconColor),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    toast.message,
                    style: AppTypography.mono(
                      fontSize: 13,
                      color: AppColors.frost,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
