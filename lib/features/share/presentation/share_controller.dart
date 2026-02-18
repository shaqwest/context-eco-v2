import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:go_router/go_router.dart';
import 'package:context_app_v2/features/dashboard/presentation/dashboard_controller.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/core/services/metadata_service.dart'; // Import MetadataService

final shareControllerProvider = Provider<ShareController>((ref) {
  return ShareController(ref);
});

class ShareController {
  final Ref _ref;
  StreamSubscription? _intentDataStreamSubscription;

  ShareController(this._ref);

  void init(BuildContext context) {
    // 1. Listen while app is in memory
    _intentDataStreamSubscription = ReceiveSharingIntent.instance
        .getMediaStream()
        .listen((List<SharedMediaFile> value) {
      if (!context.mounted) return;
      _handleSharedMedia(value, context);
    }, onError: (err) {
      debugPrint("getMediaStream error: $err");
    });

    // 2. Listen on cold start
    ReceiveSharingIntent.instance
        .getInitialMedia()
        .then((List<SharedMediaFile> value) {
      if (!context.mounted) return;
      if (value.isNotEmpty) {
        _handleSharedMedia(value, context);
        ReceiveSharingIntent.instance.reset();
      }
    });
  }

  void dispose() {
    _intentDataStreamSubscription?.cancel();
  }

  void _handleSharedMedia(List<SharedMediaFile> files, BuildContext context) {
    // Only process text (URLs)
    final textFiles =
        files.where((file) => file.type == SharedMediaType.text).toList();
    if (textFiles.isNotEmpty) {
      // Typically text shares come as a single path string
      _processSharedText(textFiles.first.path, context);
    }
  }

  Future<void> _processSharedText(String text, BuildContext context) async {
    if (text.isEmpty) return;

    // 1. Regex to extract URLs
    final urlRegExp = RegExp(
      r'https?:\/\/(?:www\.)?[-a-zA-Z0-9@:%._\+~#=]{1,256}\.[a-zA-Z0-9()]{1,6}\b(?:[-a-zA-Z0-9()@:%_\+.~#?&//=]*)',
      caseSensitive: false,
    );

    final matches = urlRegExp.allMatches(text);
    final urls = matches.map((m) => m.group(0)!).toList();

    if (urls.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("No links found to save")),
        );
      }
      return;
    }

    // 2. Quick Capture Logic: Save all found URLs immediately
    try {
      final notifier = _ref.read(dashboardControllerProvider.notifier);

      // Save all links
      for (final url in urls) {
        // Fetch title (best effort)
        String title = url;
        try {
          final fetchedTitle = await MetadataService().fetchTitle(url);
          if (fetchedTitle != null && fetchedTitle.isNotEmpty) {
            title = fetchedTitle;
          }
        } catch (_) {
          // Fallback to URL if fetch fails
        }

        await notifier.addLink(
          title: title,
          url: url,
          // BUG FIX 1: Explicitly target the Inbox ID constant
          folderId: FolderModel.inboxId,
          description: 'Quick saved from Share',
          tags: [],
        );
      }

      // 3. UI Feedback & Safe Navigation
      if (context.mounted) {
        final message = urls.length == 1
            ? "Link saved to Inbox"
            : "${urls.length} links saved to Inbox";

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: Theme.of(context).colorScheme.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );

        // BUG FIX 2: Use context.go('/') to reset stack and avoid 'pop' crashes
        context.go('/');
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text("Failed to save link: $e"),
              backgroundColor: Colors.red),
        );
      }
    }
  }
}
