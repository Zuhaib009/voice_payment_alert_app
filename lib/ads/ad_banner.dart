import 'package:material_ui/material_ui.dart';

import '../app/app_scope.dart';

/// Bottom banner. Hidden while ads are unavailable or the user is ad-free.
/// Separated from the navigation bar by a gap so it isn't tapped by mistake
/// (an AdMob placement rule).
class AdBanner extends StatelessWidget {
  const AdBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final ads = AppScope.of(context).ads;
    return ValueListenableBuilder<bool>(
      valueListenable: ads.bannersVisible,
      builder: (context, visible, _) => visible
          ? Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Center(child: ads.backend.buildBanner()),
            )
          : const SizedBox.shrink(),
    );
  }
}
