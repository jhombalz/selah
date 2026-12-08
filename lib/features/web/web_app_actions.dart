import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../common/selah_dialog.dart';
import 'web_app_controller.dart';

class WebAppActions extends StatelessWidget {
  final WebAppController controller;
  final VoidCallback? onNotes;
  final bool notesOpen;
  const WebAppActions(
      {super.key,
      required this.controller,
      this.onNotes,
      this.notesOpen = false});
  Future<void> fullscreen(BuildContext context) async {
    try {
      await controller.toggleFullscreen();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Fullscreen is unavailable here. Try the browser fullscreen option.')));
      }
    }
  }

  Widget fullscreenButton(BuildContext context) => IconButton(
      key: const ValueKey('fullscreen-reading'),
      tooltip: controller.fullscreen
          ? 'Exit fullscreen reading'
          : 'Fullscreen reading',
      onPressed: () => fullscreen(context),
      icon: Icon(
          controller.fullscreen ? Icons.fullscreen_exit : Icons.fullscreen));
  @override
  Widget build(BuildContext context) {
    if (!controller.isWeb) return const SizedBox.shrink();
    if (MediaQuery.sizeOf(context).width < 700) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        if (controller.supportsFullscreen) fullscreenButton(context),
        PopupMenuButton<String>(
            tooltip: 'Reader tools',
            onSelected: (value) {
              if (value == 'note') onNotes?.call();
              if (value == 'fullscreen') fullscreen(context);
              if (value == 'app') showGetApp(context);
            },
            itemBuilder: (_) => [
                  if (onNotes != null)
                    const PopupMenuItem(
                        value: 'note', child: Text('Note · all my notes')),
                  const PopupMenuItem(value: 'app', child: Text('Get the app')),
                ]),
      ]);
    }
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (onNotes != null)
        IconButton(
            tooltip: 'Note · all my notes',
            isSelected: notesOpen,
            onPressed: onNotes,
            icon: const Icon(Icons.note_alt_outlined),
            selectedIcon: const Icon(Icons.note_alt)),
      if (controller.supportsFullscreen) fullscreenButton(context),
      TextButton.icon(
          onPressed: () => showGetApp(context),
          icon: const Icon(Icons.android_rounded, size: 18),
          label: const Text('Get the app')),
    ]);
  }
}

Future<({String version, Uri url})?> latestAndroidRelease() async {
  final client = http.Client();
  try {
    final response = await client
        .get(Uri.parse(
            'https://api.github.com/repos/jhombalz/selah/releases/latest'))
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) return null;
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    for (final asset in json['assets'] as List) {
      final name = asset['name'], url = asset['browser_download_url'];
      if (name is String &&
          RegExp(r'^selah-v\d+\.\d+\.\d+-android\.apk$').hasMatch(name) &&
          url is String &&
          url.startsWith(
              'https://github.com/jhombalz/selah/releases/download/')) {
        return (version: json['tag_name'] as String, url: Uri.parse(url));
      }
    }
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
  return null;
}

Future<void> showGetApp(BuildContext context) async {
  final release = latestAndroidRelease();
  await showDialog<void>(
      context: context,
      builder: (context) => SelahDialog(
            title: const Text('Get SELAH for Android'),
            content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.android_rounded, size: 40),
                  const SizedBox(height: 16),
                  const Text(
                      'Read offline, keep your notes, and download verse audio on your phone.'),
                  const SizedBox(height: 12),
                  const Text(
                      'Updating? Install over your existing app to keep your data.'),
                  const SizedBox(height: 20),
                  FutureBuilder<({String version, Uri url})?>(
                      future: release,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const LinearProgressIndicator();
                        }
                        final data = snapshot.data;
                        return FilledButton.icon(
                            icon: const Icon(Icons.download_outlined),
                            label: Text(data == null
                                ? 'Open Android downloads'
                                : 'Download Android APK · ${data.version}'),
                            onPressed: () async {
                              try {
                                final opened = await launchUrl(
                                    data?.url ??
                                        Uri.parse(
                                            'https://github.com/jhombalz/selah/releases/latest'),
                                    mode: LaunchMode.externalApplication);
                                if (!opened && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text(
                                              'Could not open the download link. Please try again.')));
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text(
                                              'Could not open the download link. Please try again.')));
                                }
                              }
                            });
                      }),
                ]),
          ));
}
