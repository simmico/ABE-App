import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/utils/input_sanitiser.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../../booking/domain/models/booking_modifier.dart';
import '../../../booking/domain/services/booking_calculator_service.dart';
import '../../../venue/domain/models/commercial_venue.dart';
import '../../data/repositories/visual_contract_repository.dart';
import '../../domain/models/visual_contract_item.dart';

/// Preset studio nail photography option for previewing and uploading look listings.
class StudioPhotoSample {
  const StudioPhotoSample({
    required this.id,
    required this.label,
    required this.photoUrl,
    required this.styleCategory,
  });

  final String id;
  final String label;
  final String photoUrl;
  final String styleCategory;
}

/// Tech Portfolio Upload Screen (`TechPortfolioUploadScreen`).
///
/// Allows verified nail technicians in Cape Town (`CPT`) and Johannesburg (`JHB`)
/// to select a crisp `4:5` photo of their nail work, lock in a fixed base price
/// in ZAR and base duration in minutes, link a verified commercial studio or
/// partner salon, and toggle which optional modifiers apply to that look.
class TechPortfolioUploadScreen extends StatefulWidget {
  const TechPortfolioUploadScreen({
    super.key,
    this.techId = 'tech_cpt_01',
    this.techDisplayName = 'Nadia Jacobs',
    this.techTierBadge = TechTierBadge.certifiedPro,
    this.initialCity = 'CPT',
    this.availableVenues,
    this.allowDemoVenueFallback = true,
    this.defaultExtras,
    this.repository,
    this.onContractPublished,
    this.onContractUpdated,
    this.onContractDeleted,
    this.onBack,
    this.appBarActions,
    this.pickPhotoOverride,
    this.uploadPhotoOverride,
  });

  final String techId;
  final String techDisplayName;
  final TechTierBadge techTierBadge;
  final String initialCity;
  final List<CommercialVenue>? availableVenues;
  final bool allowDemoVenueFallback;
  final List<TechExtraOption>? defaultExtras;
  final VisualContractRepository? repository;
  final void Function(VisualContractItem createdContract)? onContractPublished;
  final void Function(VisualContractItem updatedContract)? onContractUpdated;
  final void Function(String deletedLookId)? onContractDeleted;
  final VoidCallback? onBack;
  final List<Widget>? appBarActions;
  final Future<XFile?> Function(ImageSource source)? pickPhotoOverride;
  final Future<String> Function(Uint8List bytes, String techId)?
      uploadPhotoOverride;

  /// Minimum and maximum bounds for look listing base prices and durations.
  static const int minBasePriceZar = BrandConfig.minBasePriceZar;
  static const int maxBasePriceZar = 5000;
  static const int minBaseDurationMinutes = 30;
  static const int maxBaseDurationMinutes = 300;

  static const List<StudioPhotoSample> studioPhotoSamples = <StudioPhotoSample>[
    StudioPhotoSample(
      id: 'sample_biab_french',
      label: 'Almond BIAB & Micro French (4:5 Studio Crop)',
      photoUrl: 'https://assets.glossit.co.za/studio/almond_biab_french_4x5.jpg',
      styleCategory: 'BIAB & Micro French',
    ),
    StudioPhotoSample(
      id: 'sample_glazed_gelx',
      label: 'Champagne Glazed Gel-X Extensions (4:5 Studio Crop)',
      photoUrl: 'https://assets.glossit.co.za/studio/champagne_gelx_4x5.jpg',
      styleCategory: 'Gel-X Extensions & Chrome',
    ),
    StudioPhotoSample(
      id: 'sample_velvet_cateye',
      label: 'Dusty Rose Velvet Cat-Eye Set (4:5 Studio Crop)',
      photoUrl: 'https://assets.glossit.co.za/studio/dusty_rose_cateye_4x5.jpg',
      styleCategory: 'Magnetic Velvet Gel',
    ),
    StudioPhotoSample(
      id: 'sample_tortoiseshell_art',
      label: 'Espresso & Gold Foil Hand-Painted Art (4:5 Studio Crop)',
      photoUrl: 'https://assets.glossit.co.za/studio/espresso_gold_art_4x5.jpg',
      styleCategory: 'Hand-Painted Nail Art',
    ),
  ];

  /// Default verified commercial venues in CPT and JHB (Zero House Calls).
  static List<CommercialVenue> defaultVerifiedVenues() {
    return <CommercialVenue>[
      CommercialVenue(
        id: 'venue_cpt_seapoint_01',
        name: 'Atelier Rose Studio, Sea Point',
        city: 'CPT',
        suburb: 'Sea Point',
        address: '142 Regent Road, Sea Point, Cape Town',
        type: CommercialVenueType.verifiedStudio,
        isVerified: true,
      ),
      CommercialVenue(
        id: 'venue_cpt_claremont_02',
        name: 'Cavendish Lane Nail Bar, Claremont',
        city: 'CPT',
        suburb: 'Claremont',
        address: '18 Dreyer Street, Claremont, Cape Town',
        type: CommercialVenueType.partnerSalon,
        isVerified: true,
        hourlyChairRateCents: 7000,
        addendumAccepted: true,
        receptionCheckInReady: true,
        bankDetailsVerified: true,
      ),
      CommercialVenue(
        id: 'venue_cpt_century_03',
        name: 'Canal Walk Partner Salon, Century City',
        city: 'CPT',
        suburb: 'Century City',
        address: '490 Century Boulevard, Century City, Cape Town',
        type: CommercialVenueType.partnerSalon,
        isVerified: true,
        hourlyChairRateCents: 6000,
        addendumAccepted: true,
        receptionCheckInReady: true,
        bankDetailsVerified: true,
      ),
      CommercialVenue(
        id: 'venue_cpt_gardens_04',
        name: 'Kloof Botanica Nail Bar, Gardens',
        city: 'CPT',
        suburb: 'Gardens',
        address: '72 Kloof Street, Gardens, Cape Town',
        type: CommercialVenueType.partnerSalon,
        isVerified: true,
        hourlyChairRateCents: 7000,
        addendumAccepted: true,
        receptionCheckInReady: true,
        bankDetailsVerified: true,
      ),
      CommercialVenue(
        id: 'venue_cpt_greenpoint_05',
        name: 'Somerset Silk Studio, Green Point',
        city: 'CPT',
        suburb: 'Green Point',
        address: '108 Somerset Road, Green Point, Cape Town',
        type: CommercialVenueType.verifiedStudio,
        isVerified: true,
      ),
      CommercialVenue(
        id: 'venue_jhb_rosebank_01',
        name: 'House of Alabaster, Rosebank',
        city: 'JHB',
        suburb: 'Rosebank',
        address: '24 Cradock Avenue, Rosebank, Johannesburg',
        type: CommercialVenueType.verifiedStudio,
        isVerified: true,
      ),
      CommercialVenue(
        id: 'venue_jhb_sandton_02',
        name: 'Sandton Square Studio, Sandton',
        city: 'JHB',
        suburb: 'Sandton',
        address: '88 Maude Street, Sandton, Johannesburg',
        type: CommercialVenueType.verifiedStudio,
        isVerified: true,
      ),
      CommercialVenue(
        id: 'venue_jhb_parkhurst_04',
        name: '4th Avenue Gloss Lounge, Parkhurst',
        city: 'JHB',
        suburb: 'Parkhurst',
        address: '38 4th Avenue, Parkhurst, Johannesburg',
        type: CommercialVenueType.partnerSalon,
        isVerified: true,
        hourlyChairRateCents: 7000,
        addendumAccepted: true,
        receptionCheckInReady: true,
        bankDetailsVerified: true,
      ),
      CommercialVenue(
        id: 'venue_jhb_fourways_05',
        name: 'Pineslopes Beauty Collective, Fourways',
        city: 'JHB',
        suburb: 'Fourways',
        address: '14 Witkoppen Road, Fourways, Johannesburg',
        type: CommercialVenueType.partnerSalon,
        isVerified: true,
        hourlyChairRateCents: 6000,
        addendumAccepted: true,
        receptionCheckInReady: true,
        bankDetailsVerified: true,
      ),
    ];
  }

  @override
  State<TechPortfolioUploadScreen> createState() =>
      _TechPortfolioUploadScreenState();
}

class _TechPortfolioUploadScreenState extends State<TechPortfolioUploadScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _styleController = TextEditingController();
  final TextEditingController _priceController =
      TextEditingController(text: '450');
  final TextEditingController _durationController =
      TextEditingController(text: '90');

  late VisualContractRepository _repository;
  late List<CommercialVenue> _venues;
  late List<BookingModifier> _modifierPresets;
  late Set<String> _selectedModifierIds;

  late StudioPhotoSample _selectedPhoto;
  Uint8List? _pickedPhotoBytes;
  String? _pickedPhotoSourceLabel;
  bool _isUploadingPhoto = false;
  late String _selectedCity;
  CommercialVenue? _selectedVenue;
  bool _confirmedOwnWork = false;
  String? _validationErrorMessage;
  String? _successBannerMessage;
  VisualContractItem? _editingLook;

  @override
  void initState() {
    super.initState();
    _selectedPhoto = TechPortfolioUploadScreen.studioPhotoSamples.first;
    _syncFromWidget(isInitial: true);
  }

  @override
  void didUpdateWidget(covariant TechPortfolioUploadScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository ||
        oldWidget.availableVenues != widget.availableVenues ||
        oldWidget.allowDemoVenueFallback != widget.allowDemoVenueFallback ||
        oldWidget.initialCity != widget.initialCity ||
        oldWidget.defaultExtras != widget.defaultExtras) {
      setState(() {
        _syncFromWidget(isInitial: false);
      });
    }
  }

  void _syncFromWidget({required bool isInitial}) {
    final repoVenues = widget.repository?.verifiedVenues;
    final resolvedVenues =
        (widget.availableVenues != null && widget.availableVenues!.isNotEmpty)
            ? widget.availableVenues!
            : ((repoVenues != null && repoVenues.isNotEmpty)
                ? repoVenues
                : (widget.allowDemoVenueFallback
                    ? TechPortfolioUploadScreen.defaultVerifiedVenues()
                    : const <CommercialVenue>[]));
    _venues = resolvedVenues.where((v) => v.isVerified).toList(growable: false);
    if (_venues.isEmpty && widget.allowDemoVenueFallback) {
      _venues = TechPortfolioUploadScreen.defaultVerifiedVenues();
    }
    _repository = widget.repository ??
        VisualContractRepository(verifiedVenues: _venues);

    if (isInitial || !_venues.any((v) => v.city == _selectedCity)) {
      _selectedCity = widget.initialCity.toUpperCase() == 'JHB' ? 'JHB' : 'CPT';
    }
    if (_venues.isEmpty) {
      _selectedVenue = null;
    } else if (isInitial ||
        _selectedVenue == null ||
        !_venues.any((v) => v.id == _selectedVenue!.id)) {
      _selectedVenue = _venues.firstWhere(
        (v) => v.city == _selectedCity && v.isVerified,
        orElse: () => _venues.first,
      );
      _selectedCity = _selectedVenue!.city;
    } else {
      _selectedVenue = _venues.firstWhere(
        (v) => v.id == _selectedVenue!.id,
        orElse: () => _venues.first,
      );
    }

    _modifierPresets = _buildResolvedModifiers(widget.defaultExtras);
    if (isInitial) {
      _selectedModifierIds = _modifierPresets.map((m) => m.id).toSet();
    } else {
      final availableIds = _modifierPresets.map((m) => m.id).toSet();
      _selectedModifierIds =
          _selectedModifierIds.where(availableIds.contains).toSet();
      if (_selectedModifierIds.isEmpty) {
        _selectedModifierIds = availableIds;
      }
    }
  }

  List<BookingModifier> _buildResolvedModifiers(
    List<TechExtraOption>? profileExtras,
  ) {
    final byId = <String, BookingModifier>{};
    if (profileExtras != null) {
      for (final extra in profileExtras) {
        if (extra.id.isEmpty || extra.name.isEmpty) continue;
        byId[extra.id] = BookingModifier(
          id: extra.id,
          name: extra.name,
          subtitle: 'Configured in your Profile optional extras.',
          priceZar: extra.additionalPriceZar,
          durationMinutes: extra.additionalDurationMinutes,
        );
      }
    }
    for (final preset in BookingModifier.standardPresets()) {
      byId.putIfAbsent(preset.id, () => preset);
    }
    return byId.values.toList(growable: false);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _styleController.dispose();
    _priceController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _pickPortfolioPhoto(ImageSource source) async {
    try {
      final XFile? file = widget.pickPhotoOverride != null
          ? await widget.pickPhotoOverride!(source)
          : await ImagePicker().pickImage(
              source: source,
              preferredCameraDevice: CameraDevice.rear,
              imageQuality: 85,
              maxWidth: 1600,
              maxHeight: 1600,
            );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || !mounted) return;
      setState(() {
        _pickedPhotoBytes = bytes;
        _pickedPhotoSourceLabel =
            source == ImageSource.camera ? 'Camera photo' : 'Gallery photo';
        _validationErrorMessage = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _validationErrorMessage =
            'Could not access the ${source == ImageSource.camera ? 'camera' : 'photo library'}. Please check app permissions.';
      });
    }
  }

  Future<String> _resolvePublishedPhotoUrl() async {
    final bytes = _pickedPhotoBytes;
    if (bytes == null || bytes.isEmpty) {
      if (_editingLook != null) {
        return _editingLook!.photoUrl;
      }
      throw StateError(
        'Please take or choose a photo of your nail work before publishing.',
      );
    }
    if (widget.uploadPhotoOverride != null) {
      final url = await widget.uploadPhotoOverride!(bytes, widget.techId);
      if (!url.startsWith('https://')) {
        throw StateError(
          'Uploaded photo URL must be a valid HTTPS link. Please try again.',
        );
      }
      return url;
    }
    if (Firebase.apps.isNotEmpty) {
      final ts = DateTime.now().millisecondsSinceEpoch;
      final safeTechId = InputSanitiser.sanitiseText(
        widget.techId,
        maxLength: 80,
      ).replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final ref = FirebaseStorage.instance
          .ref('visual_contracts/$safeTechId/look_$ts.jpg');
      await ref.putData(
        bytes,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final url = await ref.getDownloadURL();
      if (!url.startsWith('https://')) {
        throw StateError(
          'Could not retrieve a valid HTTPS photo URL from Storage.',
        );
      }
      return url;
    }
    // Offline/demo unit test mode when Firebase is not initialised.
    return _selectedPhoto.photoUrl;
  }

  int _estimatePartnerChairFeeCents(int durationMinutes) {
    final venue = _selectedVenue;
    if (venue == null || venue.type != CommercialVenueType.partnerSalon) {
      return 0;
    }
    final billedHalfHourBlocks = (durationMinutes + 29) ~/ 30;
    return ((billedHalfHourBlocks * venue.hourlyChairRateCents) / 2).round();
  }

  void _startEditingLook(VisualContractItem look) {
    final matchingVenue = _venues.where((v) => v.id == look.venueId).firstOrNull;
    final availableIds = _modifierPresets.map((m) => m.id).toSet();
    final lookModIds =
        look.allowedModifiers.map((m) => m.id).where(availableIds.contains).toSet();
    setState(() {
      _editingLook = look;
      _titleController.text = look.title;
      _styleController.text = look.styleCategory;
      _priceController.text = look.basePriceZar.toString();
      _durationController.text = look.baseDurationMinutes.toString();
      if (matchingVenue != null) {
        _selectedVenue = matchingVenue;
        _selectedCity = matchingVenue.city;
      }
      _selectedModifierIds =
          lookModIds.isNotEmpty ? lookModIds : Set<String>.from(availableIds);
      _pickedPhotoBytes = null;
      _pickedPhotoSourceLabel = 'Current saved photo';
      _confirmedOwnWork = true;
      _validationErrorMessage = null;
      _successBannerMessage = null;
    });
  }

  void _cancelEditing() {
    setState(() {
      _editingLook = null;
      _titleController.clear();
      _styleController.clear();
      _priceController.text = '450';
      _durationController.text = '90';
      _pickedPhotoBytes = null;
      _pickedPhotoSourceLabel = null;
      _confirmedOwnWork = false;
      _validationErrorMessage = null;
    });
  }

  Future<void> _confirmAndDeleteLook(VisualContractItem look) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: BrandConfig.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
          ),
          title: const Text('Delete this nail look?'),
          content: Text(
            'Remove "${look.title}" from your published catalogue? Clients will no longer be able to book it.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('portfolio_confirm_delete_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    final deleted = _repository.deleteVisualContract(
      look.id,
      techId: widget.techId,
    );
    if (!deleted) return;
    widget.onContractDeleted?.call(look.id);
    setState(() {
      if (_editingLook?.id == look.id) {
        _editingLook = null;
        _titleController.clear();
        _styleController.clear();
        _priceController.text = '450';
        _durationController.text = '90';
        _pickedPhotoBytes = null;
        _pickedPhotoSourceLabel = null;
        _confirmedOwnWork = false;
      }
      _successBannerMessage = 'Removed "${look.title}" from your looks.';
      _validationErrorMessage = null;
    });
  }

  Future<void> _handlePublish() async {
    if (_isUploadingPhoto) return;
    if (_editingLook == null && _pickedPhotoBytes == null) {
      setState(() {
        _validationErrorMessage =
            'Please take or choose a photo of your nail work before publishing.';
      });
      return;
    }
    if (!_confirmedOwnWork) {
      setState(() {
        _validationErrorMessage =
            'Please confirm this photo is your own work before publishing.';
      });
      return;
    }

    final rawTitle = InputSanitiser.sanitiseText(
      _titleController.text,
      maxLength: 140,
    );
    if (rawTitle.length < 4) {
      setState(() {
        _validationErrorMessage =
            'Please enter a title of at least 4 characters.';
      });
      return;
    }

    final parsedPrice = int.tryParse(_priceController.text.trim());
    if (parsedPrice == null ||
        parsedPrice < TechPortfolioUploadScreen.minBasePriceZar ||
        parsedPrice > TechPortfolioUploadScreen.maxBasePriceZar) {
      setState(() {
        _validationErrorMessage =
            'Base price must be between R${TechPortfolioUploadScreen.minBasePriceZar} and R${TechPortfolioUploadScreen.maxBasePriceZar}.';
      });
      return;
    }

    final parsedDuration = int.tryParse(_durationController.text.trim());
    if (parsedDuration == null ||
        parsedDuration < TechPortfolioUploadScreen.minBaseDurationMinutes ||
        parsedDuration > TechPortfolioUploadScreen.maxBaseDurationMinutes) {
      setState(() {
        _validationErrorMessage =
            'Est. duration must be between ${TechPortfolioUploadScreen.minBaseDurationMinutes} and ${TechPortfolioUploadScreen.maxBaseDurationMinutes} minutes.';
      });
      return;
    }

    final selectedVenue = _selectedVenue;
    if (selectedVenue == null || !selectedVenue.isVerified) {
      setState(() {
        _validationErrorMessage =
            'Every nail look must link to a verified commercial studio or partner salon.';
      });
      return;
    }

    if (selectedVenue.type == CommercialVenueType.partnerSalon) {
      final chairFeeCents = _estimatePartnerChairFeeCents(parsedDuration);
      if (!BookingCalculatorService.isChairFeeCompliant(
        parsedPrice * 100,
        chairFeeCents,
      )) {
        final minPriceZar =
            (BookingCalculatorService.minimumCompliantLookPriceCents(
                      chairFeeCents,
                    ) /
                    100)
                .ceil();
        setState(() {
          _validationErrorMessage =
              'Partner salon chair fee exceeds the 35% cap for this duration. Increase base price to at least R$minPriceZar.';
        });
        return;
      }
    }

    final rawStyle = InputSanitiser.sanitiseText(
      _styleController.text,
      maxLength: 80,
    );
    final selectedModifiers = _modifierPresets
        .where((m) => _selectedModifierIds.contains(m.id))
        .map((m) => m.toContractModifier())
        .toList(growable: false);

    setState(() {
      _isUploadingPhoto = true;
      _validationErrorMessage = null;
    });

    final String resolvedPhotoUrl;
    try {
      resolvedPhotoUrl = await _resolvePublishedPhotoUrl();
    } catch (_) {
      if (!mounted) return;
      const uploadError =
          'Could not upload your nail photo to Storage. Check your connection and try again.';
      setState(() {
        _isUploadingPhoto = false;
        _validationErrorMessage = uploadError;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(uploadError)),
      );
      return;
    }
    if (!mounted) return;

    final VisualContractItem savedLook;
    final bool wasEditing = _editingLook != null;
    try {
      if (wasEditing) {
        savedLook = _repository.updateVisualContract(
          id: _editingLook!.id,
          techId: widget.techId,
          photoUrl: resolvedPhotoUrl,
          title: rawTitle,
          basePriceZar: parsedPrice,
          baseDurationMinutes: parsedDuration,
          venueId: selectedVenue.id,
          styleCategory: rawStyle.isNotEmpty ? rawStyle : 'Custom Nail Set',
          allowedModifiers: selectedModifiers,
        );
      } else {
        savedLook = _repository.createVisualContract(
          techId: widget.techId,
          techDisplayName: widget.techDisplayName,
          techTierBadge: widget.techTierBadge,
          photoUrl: resolvedPhotoUrl,
          title: rawTitle,
          basePriceZar: parsedPrice,
          baseDurationMinutes: parsedDuration,
          venueId: selectedVenue.id,
          styleCategory: rawStyle.isNotEmpty ? rawStyle : 'Custom Nail Set',
          allowedModifiers: selectedModifiers,
        );
      }
    } on ArgumentError catch (error) {
      setState(() {
        _isUploadingPhoto = false;
        _validationErrorMessage = error.message?.toString() ??
            'Could not save nail look. Please check your inputs.';
      });
      return;
    } on StateError catch (error) {
      setState(() {
        _isUploadingPhoto = false;
        _validationErrorMessage = error.message;
      });
      return;
    }

    setState(() {
      _isUploadingPhoto = false;
      _validationErrorMessage = null;
      _editingLook = null;
      _pickedPhotoBytes = null;
      _pickedPhotoSourceLabel = null;
      _confirmedOwnWork = false;
      if (wasEditing) {
        _titleController.clear();
        _styleController.clear();
        _priceController.text = '450';
        _durationController.text = '90';
      }
      _successBannerMessage =
          '${wasEditing ? 'Updated' : 'Published'} "${savedLook.title}" (${savedLook.formattedBasePrice} • ${BrandConfig.formatDuration(savedLook.baseDurationMinutes)}).';
    });

    if (wasEditing) {
      widget.onContractUpdated?.call(savedLook);
    } else {
      widget.onContractPublished?.call(savedLook);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final previewPrice = int.tryParse(_priceController.text.trim()) ?? 450;
    final previewDuration = int.tryParse(_durationController.text.trim()) ?? 90;
    final myLooks = _repository.itemsForTech(widget.techId);
    final isEditing = _editingLook != null;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: widget.onBack != null
            ? IconButton(
                key: const Key('portfolio_upload_back_button'),
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back',
                onPressed: widget.onBack,
              )
            : null,
        title: const Text('My Looks'),
        actions: widget.appBarActions,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      isEditing ? 'Edit Nail Look' : 'Add a Nail Look',
                      style: textTheme.displaySmall,
                    ),
                  ),
                  if (isEditing)
                    TextButton.icon(
                      key: const Key('portfolio_cancel_edit_button'),
                      onPressed: _cancelEditing,
                      icon: const Icon(Icons.close, size: 16),
                      label: const Text('Cancel Edit'),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Upload a photo of your work and set your price and estimated time. Your preferred salons and optional extras are pulled automatically from your Profile settings.',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: 18),
              _buildPhotoSelectorCard(
                textTheme,
                previewPrice: previewPrice,
                previewDuration: previewDuration,
              ),
              const SizedBox(height: 20),
              _buildContractDetailsCard(
                textTheme,
                previewPrice: previewPrice,
                previewDuration: previewDuration,
              ),
              if (_validationErrorMessage != null) ...<Widget>[
                const SizedBox(height: 16),
                Semantics(
                  container: true,
                  liveRegion: true,
                  child: Container(
                    key: const Key('portfolio_validation_error'),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0x1AB85450),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: BrandConfig.errorTerracotta),
                    ),
                    child: Text(
                      _validationErrorMessage!,
                      style: const TextStyle(
                        fontFamily: BrandConfig.bodyFontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: BrandConfig.espresso,
                      ),
                    ),
                  ),
                ),
              ],
              if (_successBannerMessage != null) ...<Widget>[
                const SizedBox(height: 16),
                Semantics(
                  container: true,
                  liveRegion: true,
                  child: Container(
                    key: const Key('portfolio_published_banner'),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0x1A5E8C76),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: BrandConfig.sageSuccess),
                    ),
                    child: Text(
                      _successBannerMessage!,
                      style: const TextStyle(
                        fontFamily: BrandConfig.bodyFontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: BrandConfig.espresso,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              ElevatedButton.icon(
                key: const Key('portfolio_publish_button'),
                onPressed: _isUploadingPhoto ? null : _handlePublish,
                icon: _isUploadingPhoto
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.verified_outlined, size: 18),
                label: Text(
                  _isUploadingPhoto
                      ? 'Uploading Look...'
                      : isEditing
                          ? 'Save Changes'
                          : 'Publish Nail Set',
                ),
              ),
              const SizedBox(height: 28),
              _buildMyLooksSection(textTheme, myLooks),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoSelectorCard(
    TextTheme textTheme, {
    required int previewPrice,
    required int previewDuration,
  }) {
    return Container(
      key: const Key('portfolio_photo_selector_card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '1. Photo of Your Work',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Upload a clear photo of your completed nail set.',
            style: textTheme.bodyMedium?.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 14),
          InkWell(
            key: const Key('portfolio_photo_tap_area'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => _pickPortfolioPhoto(ImageSource.camera),
            child: Container(
              height: 200,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: BrandConfig.borderWarm),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    BrandConfig.blushSoft,
                    Color(0xFFEED5D9),
                    Color(0xFFE5C8C0),
                  ],
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (_pickedPhotoBytes != null)
                      Image.memory(
                        _pickedPhotoBytes!,
                        key: const Key('portfolio_picked_image_preview'),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Center(
                          child: Icon(
                            Icons.photo_camera_outlined,
                            color: BrandConfig.roseDark,
                            size: 34,
                          ),
                        ),
                      )
                    else if (_editingLook != null &&
                        BrandConfig.localSampleAssetForUrl(
                                _editingLook!.photoUrl) !=
                            null)
                      Image.asset(
                        BrandConfig.localSampleAssetForUrl(
                            _editingLook!.photoUrl)!,
                        key: const Key('portfolio_editing_network_preview'),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Center(
                          child: Icon(
                            Icons.brush_outlined,
                            color: BrandConfig.roseDark,
                            size: 34,
                          ),
                        ),
                      )
                    else if (_editingLook != null &&
                        _editingLook!.photoUrl.startsWith('https://'))
                      Image.network(
                        _editingLook!.photoUrl,
                        key: const Key('portfolio_editing_network_preview'),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Center(
                          child: Icon(
                            Icons.brush_outlined,
                            color: BrandConfig.roseDark,
                            size: 34,
                          ),
                        ),
                      )
                    else
                      const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.add_a_photo_outlined,
                              color: BrandConfig.roseDark,
                              size: 34,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Tap to take or choose a nail photo',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: BrandConfig.bodyFontFamily,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: BrandConfig.espresso,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (_pickedPhotoSourceLabel != null)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xE62B2123),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            _pickedPhotoSourceLabel!,
                            style: const TextStyle(
                              fontFamily: BrandConfig.bodyFontFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xF2FAF6F5),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: BrandConfig.borderWarm),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                'R$previewPrice',
                                key: const Key('portfolio_live_price_stamp'),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: BrandConfig.bodyFontFamily,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: BrandConfig.espresso,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Est. ${BrandConfig.formatDuration(previewDuration)}',
                                key: const Key('portfolio_live_duration_stamp'),
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: BrandConfig.bodyFontFamily,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: BrandConfig.roseDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('portfolio_take_photo_button'),
                  onPressed: _isUploadingPhoto
                      ? null
                      : () => _pickPortfolioPhoto(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: const Text('Take Photo'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('portfolio_pick_gallery_button'),
                  onPressed: _isUploadingPhoto
                      ? null
                      : () => _pickPortfolioPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Gallery'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
              key: const Key('portfolio_own_work_checkbox'),
              contentPadding: EdgeInsets.zero,
              activeColor: BrandConfig.roseDark,
              title: Text(
                'I confirm this photo is my own work',
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.espresso,
                  fontWeight: FontWeight.w600,
                ),
              ),
              value: _confirmedOwnWork,
              onChanged: (value) =>
                  setState(() => _confirmedOwnWork = value ?? false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContractDetailsCard(
    TextTheme textTheme, {
    required int previewPrice,
    required int previewDuration,
  }) {
    final selectedVenue = _selectedVenue;
    final isPartnerSalon =
        selectedVenue?.type == CommercialVenueType.partnerSalon;
    final estimatedChairFeeCents =
        _estimatePartnerChairFeeCents(previewDuration);
    final isChairFeeCompliant = !isPartnerSalon ||
        BookingCalculatorService.isChairFeeCompliant(
          previewPrice * 100,
          estimatedChairFeeCents,
        );
    final chairFeePct = (isPartnerSalon && previewPrice > 0)
        ? ((estimatedChairFeeCents / (previewPrice * 100)) * 100)
            .toStringAsFixed(0)
        : '0';
    final minCompliantZar = isPartnerSalon && !isChairFeeCompliant
        ? (BookingCalculatorService.minimumCompliantLookPriceCents(
                  estimatedChairFeeCents,
                ) /
                100)
            .ceil()
        : 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            '2. Look Details & Pricing',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('portfolio_title_input'),
            controller: _titleController,
            onChanged: (_) => setState(() => _validationErrorMessage = null),
            decoration: const InputDecoration(
              labelText: 'Title',
              hintText: 'e.g. Sculpted Almond BIAB & Micro French',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('portfolio_style_input'),
            controller: _styleController,
            decoration: const InputDecoration(
              labelText: 'Style / Description',
              hintText: 'e.g. Gel-X, BIAB, Chrome, Nail Art',
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const Key('portfolio_base_price_input'),
                  controller: _priceController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Base Price',
                    prefixText: 'R ',
                    hintText: '450',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  key: const Key('portfolio_base_duration_input'),
                  controller: _durationController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Est. duration',
                    suffixText: 'mins',
                    hintText: '90',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_venues.isEmpty || selectedVenue == null)
            Container(
              key: const Key('portfolio_no_verified_venues_notice'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: BrandConfig.blushSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: BrandConfig.borderWarm),
              ),
              child: Text(
                'No verified commercial studios or partner salons are live yet. Ask Glossit Ops to verify your studio in the Admin Console before publishing looks.',
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.espresso,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else ...<Widget>[
            DropdownButtonFormField<String>(
              key: const Key('portfolio_venue_dropdown'),
              initialValue: selectedVenue.id,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Commercial Studio / Partner Salon',
              ),
              items: _venues
                  .map(
                    (venue) => DropdownMenuItem<String>(
                      value: venue.id,
                      child: Text(
                        '${venue.name} (${venue.city})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (venueId) {
                if (venueId == null) return;
                final next = _venues.where((v) => v.id == venueId).firstOrNull;
                if (next == null) return;
                setState(() {
                  _selectedVenue = next;
                  _selectedCity = next.city;
                  _validationErrorMessage = null;
                });
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                Container(
                  key: const Key('portfolio_venue_type_badge'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: isPartnerSalon
                        ? BrandConfig.champagneSoft
                        : BrandConfig.blushSoft,
                    borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
                    border: Border.all(
                      color: isPartnerSalon
                          ? BrandConfig.champagne
                          : BrandConfig.borderWarm,
                    ),
                  ),
                  child: Text(
                    '${selectedVenue.type.label} • ${selectedVenue.city}',
                    style: textTheme.labelSmall?.copyWith(
                      color: BrandConfig.espresso,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (isPartnerSalon && selectedVenue != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: const Key('portfolio_chair_fee_preview'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isChairFeeCompliant
                    ? BrandConfig.sageSoft
                    : BrandConfig.errorSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isChairFeeCompliant
                      ? BrandConfig.sageSuccess
                      : BrandConfig.errorTerracotta,
                ),
              ),
              child: Text(
                isChairFeeCompliant
                    ? 'Partner Salon chair-fee estimate: R${(estimatedChairFeeCents / 100).round()} ($chairFeePct% of look price, within 35% cap at R${selectedVenue.halfHourChairRateZar}/30 min).'
                    : 'Chair fee estimate R${(estimatedChairFeeCents / 100).round()} ($chairFeePct%) exceeds the 35% Partner Salon cap. Raise base price to at least R$minCompliantZar.',
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.espresso,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Optional Add-Ons Offered',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Pulled from your Profile settings and standard presets.',
            style: textTheme.bodySmall?.copyWith(color: BrandConfig.textMuted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _modifierPresets.map((mod) {
              final selected = _selectedModifierIds.contains(mod.id);
              return FilterChip(
                key: Key('portfolio_modifier_chip_${mod.id}'),
                label: Text('${mod.name} (+R${mod.priceZar})'),
                selected: selected,
                selectedColor: BrandConfig.blushSoft,
                onSelected: (value) {
                  setState(() {
                    if (value) {
                      _selectedModifierIds.add(mod.id);
                    } else {
                      _selectedModifierIds.remove(mod.id);
                    }
                  });
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildMyLooksSection(
    TextTheme textTheme,
    List<VisualContractItem> myLooks,
  ) {
    return Container(
      key: const Key('portfolio_my_looks_section'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'My Published Looks (${myLooks.length})',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'Edit prices, venues, or details anytime, or remove looks no longer offered.',
            style: textTheme.bodySmall?.copyWith(color: BrandConfig.textMuted),
          ),
          const SizedBox(height: 14),
          if (myLooks.isEmpty)
            Text(
              'No published looks yet. Add your first nail look above.',
              style: textTheme.bodyMedium?.copyWith(color: BrandConfig.textMuted),
            )
          else
            for (final look in myLooks) ...<Widget>[
              Container(
                key: Key('my_look_card_${look.id}'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: BrandConfig.bgCream,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _editingLook?.id == look.id
                        ? BrandConfig.rosePrimary
                        : BrandConfig.borderWarm,
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 56,
                        height: 56,
                        child: BrandConfig.localSampleAssetForUrl(
                                    look.photoUrl) !=
                                null
                            ? Image.asset(
                                BrandConfig.localSampleAssetForUrl(
                                    look.photoUrl)!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  color: BrandConfig.blushSoft,
                                  child: const Icon(
                                    Icons.brush_outlined,
                                    color: BrandConfig.roseDark,
                                  ),
                                ),
                              )
                            : look.photoUrl.startsWith('https://')
                            ? Image.network(
                                look.photoUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  color: BrandConfig.blushSoft,
                                  child: const Icon(
                                    Icons.brush_outlined,
                                    color: BrandConfig.roseDark,
                                  ),
                                ),
                              )
                            : Container(
                                color: BrandConfig.blushSoft,
                                child: const Icon(
                                  Icons.brush_outlined,
                                  color: BrandConfig.roseDark,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            look.title,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${look.formattedBasePrice} • ${BrandConfig.formatDuration(look.baseDurationMinutes)} • ${look.venueName}',
                            style: textTheme.bodySmall?.copyWith(
                              color: BrandConfig.textMuted,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: Key('my_look_edit_${look.id}'),
                      tooltip: 'Edit look',
                      icon: const Icon(
                        Icons.edit_outlined,
                        color: BrandConfig.espresso,
                      ),
                      onPressed: () => _startEditingLook(look),
                    ),
                    IconButton(
                      key: Key('my_look_delete_${look.id}'),
                      tooltip: 'Delete look',
                      icon: const Icon(
                        Icons.delete_outline,
                        color: BrandConfig.errorTerracotta,
                      ),
                      onPressed: () => _confirmAndDeleteLook(look),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}
