/// Execution mode derived from docs/wake-pc.sh (`--magic-only` vs `--full`).
enum WakeMode {
  /// Send Wake-on-LAN UDP magic packet directly (`-m` / `--magic-only`).
  magic,

  /// Login to OpenWrt router ubus, reapply port-forwarding rules, then send UDP magic packet (`-f` / `--full`).
  full;

  String get wireValue => name;

  static WakeMode fromString(String? value) {
    return switch (value?.toLowerCase()) {
      'full' || 'chain' => WakeMode.full,
      _ => WakeMode.magic,
    };
  }
}
