import 'package:flutter/material.dart';

import '../data/settings.dart';
import '../l10n.dart';
import '../native/app_lock.dart';
import '../theme.dart';
import 'common.dart';

/// يغطي السجل بشاشة قفل لما يكون "قفل السجل" مفعّل وما انفتح بهالجلسة.
/// وهو مقفول ما بنبني السجل أصلًا، حتى ما يبين شي من ورا.
class HistoryLockGate extends StatelessWidget {
  final Widget child;
  const HistoryLockGate({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppSettings.instance, AppLock.instance]),
      builder: (context, _) =>
          AppLock.instance.historyLocked ? const HistoryLockOverlay() : child,
    );
  }
}

class HistoryLockOverlay extends StatelessWidget {
  const HistoryLockOverlay({super.key});

  Future<void> _unlock(BuildContext context) async {
    final r = await AppLock.instance.unlock();
    final msg = authOutcomeMessage(r);
    if (msg != null && context.mounted) showToast(context, msg);
  }

  @override
  Widget build(BuildContext context) {
    final busy = AppLock.instance.busy;
    return Semantics(
      container: true,
      label: tr('السجل مقفول', 'History is locked'),
      child: Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(32, 24, 32, 110),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: AppColors.limeSoft,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.limeLine),
                ),
                child:
                    Icon(Icons.lock_rounded, size: 38, color: AppColors.accent),
              ),
              SizedBox(height: 20),
              Text(
                tr('السجل مقفول', 'History is locked'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: AppColors.tx),
              ),
              SizedBox(height: 8),
              Text(
                tr('افتحه ببصمة الوجه أو الإصبع، أو برمز جهازك.',
                    'Unlock it with your face, fingerprint or device passcode.'),
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.mut, height: 1.5),
              ),
              SizedBox(height: 24),
              SizedBox(
                width: 220,
                child: PrimaryButton(
                  label: tr('افتح', 'Unlock'),
                  icon: Icons.fingerprint_rounded,
                  iconFirst: true,
                  onTap: busy ? null : () => _unlock(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
