import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../common/extensions/build_context_ext.dart';
import '../../../../common/widgets/app_platform_modal_sheet.dart';
import '../../../../common/widgets/app_platform_text_button.dart';

class DeliveryTutorial extends StatelessWidget {
  const DeliveryTutorial({
    super.key,
    required this.day,
    required this.skipped,
    required this.onSkip,
  });

  final int day;
  final bool skipped;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final strings = context.localization;
    final tips = [
      strings.tutorialSelect,
      strings.tutorialDeadline,
      strings.tutorialCapacity,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!skipped && day <= tips.length) ...[
          Text(tips[day - 1], style: Theme.of(context).textTheme.bodyMedium),
          AppPlatformTextButton(text: strings.tutorialSkip, onPressed: onSkip),
        ] else
          AppPlatformTextButton(
            text: strings.tutorialHelp,
            onPressed: () => showAppModalSheet<void>(
              context,
              builder: (context) => SingleChildScrollView(
                padding: EdgeInsets.all(20.r),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      strings.tutorialHelp,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    for (final tip in [...tips, strings.tutorialPair]) ...[
                      SizedBox(height: 12.h),
                      Text(tip, style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
