import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';

/// Pure `#FFFFFF` Inspector Side-Panel used in Desktop Master-Detail splits (`55% / 45%`)
/// and as a responsive bottom sheet / slide-over drawer on Tablet and Mobile.
class AdminInspectorDrawer extends StatelessWidget {
  const AdminInspectorDrawer({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
    this.onClose,
    this.footer,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final VoidCallback? onClose;
  final Widget? footer;

  /// Opens [inspector] as a full-height responsive bottom sheet on Tablet/Mobile
  /// or right-aligned drawer when Desktop inline panel is not active.
  static Future<T?> showResponsiveSheet<T>({
    required BuildContext context,
    required String title,
    String? subtitle,
    required WidgetBuilder builder,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: BrandConfig.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(BrandConfig.largeCardRadius),
        ),
      ),
      builder: (sheetContext) {
        final mediaQuery = MediaQuery.of(sheetContext);
        final availableHeight =
            (mediaQuery.size.height - mediaQuery.viewInsets.bottom) * 0.88;
        final clampedHeight = availableHeight.clamp(
          260.0,
          mediaQuery.size.height * 0.86,
        );
        return Padding(
          padding: EdgeInsets.only(bottom: mediaQuery.viewInsets.bottom),
          child: SizedBox(
            height: clampedHeight,
            child: AdminInspectorDrawer(
              title: title,
              subtitle: subtitle,
              onClose: () => Navigator.of(sheetContext).pop(),
              child: builder(sheetContext),
            ),
          ),
        );
      },
    );
  }

  /// Displays a Warm Luxury confirmation dialog before destructive or financial actions.
  static Future<bool> confirmAction({
    required BuildContext context,
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    bool isDestructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('admin_confirm_dialog'),
        backgroundColor: BrandConfig.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        ),
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          OutlinedButton(
            key: const Key('admin_confirm_cancel_button'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(cancelLabel),
          ),
          ElevatedButton(
            key: const Key('admin_confirm_proceed_button'),
            style: isDestructive
                ? ElevatedButton.styleFrom(
                    backgroundColor: BrandConfig.errorTerracotta,
                    foregroundColor: BrandConfig.surfaceCard,
                  )
                : null,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: BrandConfig.surfaceCard,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(
            left: BorderSide(color: BrandConfig.borderWarm),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: BrandConfig.borderWarm),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          style: textTheme.headlineMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (subtitle != null &&
                            subtitle!.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: textTheme.bodySmall?.copyWith(
                              color: BrandConfig.textMuted,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (onClose != null)
                    IconButton(
                      key: const Key('admin_inspector_close_button'),
                      tooltip: 'Close inspector',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: onClose,
                    ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: child,
              ),
            ),
            if (footer != null)
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                decoration: const BoxDecoration(
                  color: BrandConfig.bgCream,
                  border: Border(
                    top: BorderSide(color: BrandConfig.borderWarm),
                  ),
                ),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}
