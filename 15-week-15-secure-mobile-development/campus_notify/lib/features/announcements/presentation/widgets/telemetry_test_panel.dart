import 'package:flutter/material.dart';

import '../../../../core/telemetry.dart';

/// Panel khusus build uji (`--dart-define=TELEMETRY_TEST=true`): mengirim satu
/// error non-fatal dan satu crash fatal buatan ke Crashlytics.
class TelemetryTestPanel extends StatelessWidget {
  const TelemetryTestPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Uji telemetry (build beta)'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: Telemetry.recordTestNonFatal,
                    child: const Text('Kirim error non-fatal'),
                  ),
                  OutlinedButton(
                    onPressed: Telemetry.crashForTest,
                    child: const Text('Uji crash fatal'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
