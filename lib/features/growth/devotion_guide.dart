import 'package:flutter/material.dart';
import '../common/selah_dialog.dart';

const devotionSteps = [
  (title: 'Pause', detail: 'Take a breath and ask God to help you listen.'),
  (
    title: 'Read',
    detail:
        'Open the passage in the Bible. Tap Continue reflection when you are ready to return.'
  ),
  (
    title: 'Reflect',
    detail:
        'Write what you noticed or a question you have. You can use the microphone to speak your reflection.'
  ),
  (
    title: 'Pray',
    detail:
        'Respond to God in your own words. A simple, honest prayer is enough.'
  ),
  (
    title: 'Act',
    detail:
        'Choose one small way to live out what you read. Return later to note how it went.'
  ),
];

class DevotionInstructions extends StatelessWidget {
  const DevotionInstructions({super.key});
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < devotionSteps.length; i++)
            Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                        radius: 18,
                        backgroundColor:
                            Theme.of(context).colorScheme.primaryContainer,
                        child: Text('${i + 1}',
                            style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onPrimaryContainer))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(devotionSteps[i].title,
                              style: Theme.of(context).textTheme.titleSmall),
                          const SizedBox(height: 4),
                          Text(devotionSteps[i].detail),
                        ])),
                  ],
                )),
          const Text(
              'Go at your own pace. You can skip a step or come back later. Your writing saves automatically on this device.'),
        ],
      );
}

Future<void> showDevotionInstructions(BuildContext context) => showDialog<void>(
      context: context,
      builder: (context) => SelahDialog(
        title: const Text('How to use Devotion'),
        content: const DevotionInstructions(),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Got it'))
        ],
      ),
    );
