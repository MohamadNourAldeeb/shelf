import 'package:material_ui/material_ui.dart';

import '../../app/data_saver.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';

/// The player's bottom toast when the data saver lowered the quality
/// (design DataSaverPlayer): «الاتصال ضعيف، فخفّضنا الدقة إلى 480p» with a
/// button that goes back to the higher one.
class DataSaverToast extends StatelessWidget {
  const DataSaverToast({
    super.key,
    required this.why,
    required this.lowered,
    required this.higher,
    required this.onRestore,
  });

  final SaverWhy why;

  /// The quality playing now and the one it would have been, e.g. 480, 1080.
  final int lowered;
  final int higher;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final l = S.of(context);
    final c = context.colors;
    final q = '${lowered}p';
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Tok.rCard),
        border: Border.all(color: c.primaryStrong.withValues(alpha: 0.5)),
        boxShadow: const [BoxShadow(blurRadius: 18, color: Color(0x66000000))],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.eco_outlined, color: c.primaryStrong),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  why == SaverWhy.weak
                      ? l.saverToastWeak(q)
                      : l.saverToastMobile(q),
                  style: context.text.titleSmall,
                ),
                Text(l.saverToastBody, style: context.text.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: onRestore, child: Text('${higher}p')),
        ],
      ),
    );
  }
}
