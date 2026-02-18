import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:go_router/go_router.dart';
import 'package:context_app_v2/features/dashboard/presentation/dashboard_controller.dart';
import 'package:context_app_v2/features/dashboard/domain/folder_model.dart';
import 'package:context_app_v2/core/services/metadata_service.dart';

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

    // 2. Fetch metadata & save
    try {
      final notifier = _ref.read(dashboardControllerProvider.notifier);

      for (final url in urls) {
        // Fetch full metadata (best effort)
        PageMetadata meta;
        try {
          meta = await MetadataService().fetchMetadata(url);
        } catch (_) {
          meta = PageMetadata(
            title: url,
            description: '',
            imageUrl: '',
            domain: Uri.tryParse(url)?.host ?? '',
          );
        }

        await notifier.addLink(
          title: meta.title,
          url: url,
          folderId: FolderModel.inboxId,
          description: meta.description,
          imageUrl: meta.imageUrl.isNotEmpty ? meta.imageUrl : null,
          domain: meta.domain.isNotEmpty ? meta.domain : null,
          tags: [],
        );
      }

      // 3. Show post-share dialog
      if (context.mounted) {
        final linkCount = urls.length;
        final message = linkCount == 1
            ? "Link saved to Inbox"
            : "$linkCount links saved to Inbox";

        _showPostShareDialog(context, message);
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

  void _showPostShareDialog(BuildContext context, String message) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.outline.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),

              // Success icon
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_rounded,
                    color: Colors.green, size: 32),
              ),
              const SizedBox(height: 16),

              // Title
              Text(message,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text("What would you like to do?",
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: colorScheme.onSurfaceVariant)),
              const SizedBox(height: 24),

              // Stay in Context — primary action
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    context.go('/');
                  },
                  icon: const Icon(Icons.home_rounded, size: 20),
                  label: const Text("Stay in Context",
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Go back — secondary action
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    SystemNavigator.pop();
                  },
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                  label: const Text("Go Back",
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    side: BorderSide(
                        color: colorScheme.outline.withValues(alpha: 0.3)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
