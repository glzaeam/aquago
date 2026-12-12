import 'package:firebase_auth/firebase_auth.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/saved_address.dart';
import '../../services/address_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/choice_tile.dart';
import 'map_picker_screen.dart';

class SavedAddressesScreen extends StatefulWidget {
  const SavedAddressesScreen({super.key});
  @override
  State<SavedAddressesScreen> createState() => _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends State<SavedAddressesScreen> {
  Future<void> _addOrEdit({SavedAddress? existing}) async {
    final labelController = TextEditingController(
      text: existing?.label ?? 'Home',
    );
    final addressController = TextEditingController(
      text: existing?.address ?? '',
    );
    var label = existing?.label ?? 'Home';
    var saving = false;
    LatLng? pin = existing?.latitude != null &&
            existing?.longitude != null
        ? LatLng(existing!.latitude!, existing.longitude!)
        : null;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add address' : 'Edit address'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: label,
                style: Theme.of(context).textTheme.bodyLarge,
                items: const [
                  DropdownMenuItem(value: 'Home', child: Text('Home')),
                  DropdownMenuItem(value: 'Work', child: Text('Work')),
                  DropdownMenuItem(value: 'Other', child: Text('Other')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => label = value);
                  }
                },
              ),
              const SizedBox(height: 12),
              CustomTextField(label: 'Address', controller: addressController),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () async {
                  final result = await Navigator.of(dialogContext).push<LatLng>(
                    MaterialPageRoute(
                      builder: (_) => MapPickerScreen(initial: pin),
                    ),
                  );
                  if (result != null) {
                    setDialogState(() => pin = result);
                  }
                },
                icon: const Icon(Icons.location_on),
                label: Text(pin == null ? 'Set pin' : 'Pin added'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final address = addressController.text.trim();
                      if (address.isEmpty) return;
                      setDialogState(() => saving = true);
                      try {
                        final uid = FirebaseAuth.instance.currentUser?.uid;
                        if (uid == null) return;
                        if (existing == null) {
                          await AddressService.instance.add(
                            uid: uid,
                            label: label,
                            address: address,
                            latitude: pin?.latitude,
                            longitude: pin?.longitude,
                          );
                        } else {
                          await AddressService.instance.update(
                            uid: uid,
                            address: SavedAddress(
                              id: existing.id,
                              label: label,
                              address: address,
                              isDefault: existing.isDefault,
                              createdAt: existing.createdAt,
                              latitude: pin?.latitude,
                              longitude: pin?.longitude,
                            ),
                          );
                        }
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop(true);
                        }
                      } catch (error) {
                        setDialogState(() => saving = false);
                        if (dialogContext.mounted) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(content: Text(error.toString())),
                          );
                        }
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save'),
            ),
          ],
        ),
      ),
    );
    labelController.dispose();
    addressController.dispose();
    if (confirmed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(existing == null ? 'Address added' : 'Address updated'),
        ),
      );
    }
  }

  Future<void> _delete(SavedAddress address) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete address?'),
        content: Text('Delete "${address.label}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await AddressService.instance.delete(uid, address.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Address deleted')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Saved addresses')),
      body: uid == null
          ? const Center(child: Text('Sign in to view addresses'))
          : StreamBuilder<List<SavedAddress>>(
              stream: AddressService.instance.streamAddresses(uid),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Could not load addresses'),
                        TextButton(
                          onPressed: () => setState(() {}),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final addresses = snapshot.data!;
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  children: [
                    if (addresses.isEmpty)
                      AppCard(
                        child: Text(
                          'No saved addresses yet.',
                          style: context.tBody,
                        ),
                      ),
                    for (final address in addresses)
                      AppCard(
                        onTap: () => AddressService.instance.setDefault(
                          uid,
                          address.id,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.primaryLight,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                switch (address.label) {
                                  'Home' => LucideIcons.house,
                                  'Work' => LucideIcons.briefcase,
                                  _ => LucideIcons.mapPin,
                                },
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(address.label, style: context.tTitle),
                                      if (address.isDefault) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFDCFCE7),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            'Default',
                                            style: context.tBody.copyWith(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.success,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  Text(
                                    address.address,
                                    style: context.tBody.copyWith(fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Edit',
                              onPressed: () => _addOrEdit(existing: address),
                              icon: const Icon(
                                LucideIcons.pencil,
                                size: 18,
                                color: AppColors.primary,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              onPressed: () => _delete(address),
                              icon: const Icon(
                                LucideIcons.trash2,
                                size: 18,
                                color: AppColors.errorText,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
      floatingActionButton: uid == null
          ? null
          : FloatingActionButton(
              onPressed: () => _addOrEdit(),
              tooltip: 'Add address',
              child: const Icon(LucideIcons.plus),
            ),
    );
  }
}