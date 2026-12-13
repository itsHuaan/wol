import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'wol_button.dart';
import 'wol_modal.dart';

Future<void> showWolHelpModal({required BuildContext context}) {
  return showWolModal<void>(
    context: context,
    builder: (_) => const _WolHelpDialog(),
  );
}

class _WolHelpDialog extends StatelessWidget {
  const _WolHelpDialog();

  @override
  Widget build(BuildContext context) {
    return WolModalShell(
      maxWidth: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const WolModalHeader(
            eyebrow: 'SETUP GUIDE',
            title: 'How Wake-on-LAN Works',
            leadingIcon: Icons.help_outline,
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Wake-on-LAN sends a small UDP "magic packet" containing your target computer\'s MAC address. If a computer isn\'t waking up, check these 4 things:',
                    style: AppTypography.sans(
                      fontSize: 13,
                      color: AppColors.ash300,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const _GuideStep(
                    stepNumber: '1',
                    title: 'Enable WoL in BIOS & OS',
                    body:
                        'Turn on "Wake on PCIe / LAN" in BIOS/UEFI. On Windows, open Device Manager -> Network Adapter -> Power Management and enable "Allow this device to wake the computer" and "Only allow a magic packet".',
                  ),
                  const SizedBox(height: 12),
                  const _GuideStep(
                    stepNumber: '2',
                    title: 'Prefer LAN Broadcast on Home Wi-Fi',
                    body:
                        'Use 255.255.255.255 (or your subnet\'s .255 address like 192.168.1.255) on UDP port 9. Using a specific device IP can stop working a few minutes after shutdown when router ARP caches expire.',
                  ),
                  const SizedBox(height: 12),
                  const _GuideStep(
                    stepNumber: '3',
                    title: 'Find Your MAC Address',
                    body:
                        'On Windows run "ipconfig /all" (look for Physical Address). On Linux/macOS run "ip link" or "ifconfig", or check your router\'s connected devices page.',
                  ),
                  const SizedBox(height: 12),
                  const _GuideStep(
                    stepNumber: '4',
                    title: 'One-Way Signal',
                    body:
                        'Wake-on-LAN has no built-in reply. "Packet Sent" confirms your device dispatched the UDP packet locally — allow 10–30 seconds for the target PC to boot.',
                  ),
                ],
              ),
            ),
          ),
          WolModalFooter(
            children: [
              WolButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Got it'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GuideStep extends StatelessWidget {
  const _GuideStep({
    required this.stepNumber,
    required this.title,
    required this.body,
  });

  final String stepNumber;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.graphite950.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.graphite800),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.busbar500.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: AppColors.busbar500.withValues(alpha: 0.4),
              ),
            ),
            child: Text(
              stepNumber,
              style: AppTypography.mono(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.busbar400,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.sans(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.frost,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: AppTypography.sans(
                    fontSize: 12,
                    color: AppColors.ash400,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
