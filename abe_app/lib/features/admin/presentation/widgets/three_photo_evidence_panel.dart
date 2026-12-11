import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';

/// 3-Photo Dispute Evidence Panel displaying:
/// 1. Booked Look, 2. Finished Nails, 3. Client Photo
/// with real `Image.network`, clean fallback, and fullscreen tap-to-zoom lightbox.
class ThreePhotoEvidencePanel extends StatelessWidget {
  const ThreePhotoEvidencePanel({
    super.key,
    required this.ticketId,
    required this.portfolioPhotoUrl,
    required this.techLiveCompletionPhotoUrl,
    required this.clientComplaintPhotoUrl,
  });

  final String ticketId;
  final String portfolioPhotoUrl;
  final String techLiveCompletionPhotoUrl;
  final String clientComplaintPhotoUrl;

  void _openLightbox(BuildContext context, int initialIndex) {
    final items = <({String label, String url, Color accent})>[
      (
        label: '1. Booked Look',
        url: portfolioPhotoUrl,
        accent: BrandConfig.champagne,
      ),
      (
        label: '2. Finished Nails',
        url: techLiveCompletionPhotoUrl,
        accent: BrandConfig.sageSuccess,
      ),
      (
        label: '3. Client Photo',
        url: clientComplaintPhotoUrl,
        accent: BrandConfig.rosePrimary,
      ),
    ];

    showDialog<void>(
      context: context,
      builder: (dialogContext) => _EvidenceLightboxDialog(
        items: items,
        initialIndex: initialIndex,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[
      _EvidencePhotoTile(
        key: Key('dispute_photo_booked_$ticketId'),
        label: '1. Booked Look',
        url: portfolioPhotoUrl,
        accent: BrandConfig.champagne,
        onTap: () => _openLightbox(context, 0),
      ),
      _EvidencePhotoTile(
        key: Key('dispute_photo_finished_$ticketId'),
        label: '2. Finished Nails',
        url: techLiveCompletionPhotoUrl,
        accent: BrandConfig.sageSuccess,
        onTap: () => _openLightbox(context, 1),
      ),
      _EvidencePhotoTile(
        key: Key('dispute_photo_client_$ticketId'),
        label: '3. Client Photo',
        url: clientComplaintPhotoUrl,
        accent: BrandConfig.rosePrimary,
        onTap: () => _openLightbox(context, 2),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 460) {
          return SizedBox(
            height: 158,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: tiles.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, idx) => SizedBox(width: 156, child: tiles[idx]),
            ),
          );
        }
        return Row(
          children: <Widget>[
            Expanded(child: tiles[0]),
            const SizedBox(width: 8),
            Expanded(child: tiles[1]),
            const SizedBox(width: 8),
            Expanded(child: tiles[2]),
          ],
        );
      },
    );
  }
}

class _EvidencePhotoTile extends StatelessWidget {
  const _EvidencePhotoTile({
    super.key,
    required this.label,
    required this.url,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final String url;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: BrandConfig.bgCream,
          borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
          border: Border.all(color: accent),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 86,
                width: double.infinity,
                child: _NetworkEvidenceImage(url: url, accent: accent),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: BrandConfig.espresso,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Tap to zoom',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: BrandConfig.roseDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NetworkEvidenceImage extends StatelessWidget {
  const _NetworkEvidenceImage({
    required this.url,
    required this.accent,
    this.fit = BoxFit.cover,
  });

  final String url;
  final Color accent;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (url.trim().isEmpty) {
      return _fallbackPlaceholder();
    }
    return Image.network(
      url,
      fit: fit,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Container(
          color: BrandConfig.blushSoft,
          alignment: Alignment.center,
          child: Icon(
            Icons.photo_camera_outlined,
            color: accent,
            size: 24,
          ),
        );
      },
      errorBuilder: (_, _, _) => _fallbackPlaceholder(),
    );
  }

  Widget _fallbackPlaceholder() {
    return Container(
      color: BrandConfig.blushSoft,
      padding: const EdgeInsets.all(6),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(Icons.image_outlined, size: 22, color: accent),
          const SizedBox(height: 4),
          Text(
            url.split('/').last.split('?').first,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              color: BrandConfig.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _EvidenceLightboxDialog extends StatefulWidget {
  const _EvidenceLightboxDialog({
    required this.items,
    required this.initialIndex,
  });

  final List<({String label, String url, Color accent})> items;
  final int initialIndex;

  @override
  State<_EvidenceLightboxDialog> createState() =>
      _EvidenceLightboxDialogState();
}

class _EvidenceLightboxDialogState extends State<_EvidenceLightboxDialog> {
  late int _activeIndex;

  @override
  void initState() {
    super.initState();
    _activeIndex = widget.initialIndex;
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.items[_activeIndex];
    return Dialog(
      key: const Key('dispute_lightbox_dialog'),
      backgroundColor: BrandConfig.surfaceCard,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandConfig.largeCardRadius),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 640),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '3-Photo Evidence Lightbox • ${active.label}',
                      style: Theme.of(context).textTheme.headlineMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    key: const Key('dispute_lightbox_close'),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  child: Container(
                    color: BrandConfig.bgCream,
                    child: InteractiveViewer(
                      minScale: 1.0,
                      maxScale: 4.0,
                      child: Center(
                        child: _NetworkEvidenceImage(
                          url: active.url,
                          accent: active.accent,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  for (var i = 0; i < widget.items.length; i++) ...<Widget>[
                    Expanded(
                      child: OutlinedButton(
                        key: Key('dispute_lightbox_tab_$i'),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: _activeIndex == i
                              ? BrandConfig.blushSoft
                              : BrandConfig.surfaceCard,
                          side: BorderSide(
                            color: _activeIndex == i
                                ? BrandConfig.roseDark
                                : BrandConfig.borderWarm,
                          ),
                        ),
                        onPressed: () => setState(() => _activeIndex = i),
                        child: Text(
                          widget.items[i].label,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    if (i < widget.items.length - 1) const SizedBox(width: 8),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
