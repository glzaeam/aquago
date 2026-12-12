import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../widgets/app_card.dart';
import '../../widgets/choice_tile.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/filter_bar.dart';
import '../../widgets/info_row.dart';
import '../../widgets/qty_stepper.dart';
import '../../widgets/section_header.dart';
import 'order_confirmation_screen.dart';
import '../../services/station_settings_service.dart';
import '../../services/user_settings_service.dart';
import '../../services/address_service.dart';
import '../../models/settings_validators.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:latlong2/latlong.dart';

import '../../models/saved_address.dart';
import 'map_picker_screen.dart';

class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key, this.initialProduct, this.initialQty = 2});

  final Product? initialProduct;
  final int initialQty;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  static const _days = ['Today', 'Tomorrow'];
  late Product _product = widget.initialProduct ?? kProducts.first;
  late int _qty = widget.initialQty;
  late final TextEditingController _address;
  int _day = 0;
  int _slot = 0;
  PaymentMethod _payment = PaymentMethod.cash;
  bool _saveAddress = false;
  bool _submitting = false;
  LatLng? _deliveryPin;

  @override
  void initState() {
    super.initState();
    final profile = UserSettingsService.instance.profile;
    _address = TextEditingController(text: profile?.address ?? '');
    _payment = profile?.defaultPayment == 'gcash'
        ? PaymentMethod.gcash
        : PaymentMethod.cash;
  }

  int get _fee {
    final settings = StationSettingsService.instance.settings;
    return calculateDeliveryFee(
      quantity: _qty,
      deliveryFee: settings.deliveryFee,
      freeDeliveryMinGallons: settings.freeDeliveryMinGallons,
    );
  }

  int get _subtotal => _product.price * _qty;

  List<String> get _slots {
    final settings = StationSettingsService.instance.settings;
    final day = DateTime.now().add(Duration(days: _day));
    final days = const ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
    final hours = settings.hours[days[day.weekday - 1]]!;
    return generateDeliverySlots(
      day: day,
      open: hours.open,
      close: hours.close,
      closed: hours.closed,
    );
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _placeOrder() async {
    if (_submitting) return;
    if (_address.text.trim().isEmpty) {
      showToast(context, 'Enter a delivery address.');
      return;
    }
    final slots = _slots;
    if (slots.isEmpty) {
      showToast(context, 'The station is closed on this day.');
      return;
    }
    if (_slot >= slots.length) _slot = 0;
    final selectedDay = DateTime.now().add(Duration(days: _day));
    final selectedDayLabel = _days[_day];
    final selectedSlot = slots[_slot];
    final scheduledStart = _scheduledStart(selectedDay, selectedSlot);
    if (scheduledStart == null) {
      showToast(context, 'Could not read the selected delivery time.');
      return;
    }
    setState(() => _submitting = true);
    if (_saveAddress) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        try {
          await AddressService.instance.add(
            uid: uid,
            label: 'Other',
            address: _address.text,
            latitude: _deliveryPin?.latitude,
            longitude: _deliveryPin?.longitude,
          );
        } catch (error) {
          if (!mounted) return;
          showToast(context, error.toString());
          setState(() => _submitting = false);
          return;
        }
      }
    }
    if (!mounted) return;
    try {
      final order = await AppStore.instance.placeOrder(
        product: _product,
        quantity: _qty,
        address: _address.text.trim(),
        schedule: '$selectedDayLabel, $selectedSlot',
        payment: _payment,
        scheduledStart: scheduledStart,
        deliveryLat: _deliveryPin?.latitude,
        deliveryLng: _deliveryPin?.longitude,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => OrderConfirmationScreen(order: order),
        ),
      );
    } catch (error) {
      if (mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  DateTime? _scheduledStart(DateTime day, String slot) {
    final startText = slot.split('-').first.trim();
    final match = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)$',
      caseSensitive: false,
    ).firstMatch(startText);
    if (match == null) return null;

    var hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    final period = match.group(3)!.toUpperCase();
    if (hour < 1 || hour > 12 || minute > 59) return null;
    if (period == 'PM' && hour != 12) hour += 12;
    if (period == 'AM' && hour == 12) hour = 0;
    return DateTime(day.year, day.month, day.day, hour, minute);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Place an order')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          const SectionHeader('Product'),
          for (var i = 0; i < kProducts.length; i++)
            if (StationSettingsService.instance.settings.products[i].available)
              ChoiceTile(
                title: kProducts[i].name,
                subtitle: kProducts[i].description,
                trailing: peso(
                  StationSettingsService.instance.settings.products[i].price,
                ),
                icon: kProducts[i].icon,
                selected: _product.id == kProducts[i].id,
                onTap: () => setState(
                  () => _product = kProducts[i].copyWith(
                    price: StationSettingsService
                        .instance
                        .settings
                        .products[i]
                        .price,
                  ),
                ),
              ),
          AppCard(
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    LucideIcons.package,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Quantity', style: context.tTitle),
                      Text(
                        '${peso(_product.price)} each',
                        style: context.tBody,
                      ),
                    ],
                  ),
                ),
                QtyStepper(
                  value: _qty,
                  max: 20,
                  onChanged: (v) => setState(() => _qty = v),
                ),
              ],
            ),
          ),
          const SectionHeader('Delivery'),
          Builder(
            builder: (context) {
              final uid = FirebaseAuth.instance.currentUser?.uid;
              if (uid == null) return const SizedBox.shrink();
              return StreamBuilder<List<SavedAddress>>(
                stream: AddressService.instance.streamAddresses(uid),
                builder: (context, snapshot) {
                  final addresses = snapshot.data ?? const <SavedAddress>[];
                  if (addresses.isEmpty) return const SizedBox.shrink();
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final address in addresses)
                        ChoiceChip(
                          label: Text(address.label),
                          selected: _address.text == address.address,
                          onSelected: (_) => setState(() {
                            _address.text = address.address;
                            _deliveryPin =
                                address.latitude != null &&
                                    address.longitude != null
                                ? LatLng(address.latitude!, address.longitude!)
                                : null;
                          }),
                        ),
                    ],
                  );
                },
              );
            },
          ),
          CustomTextField(
            label: 'Delivery address',
            controller: _address,
            prefixIcon: LucideIcons.mapPin,
            textInputAction: TextInputAction.done,
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Row(
              children: [
                const Icon(LucideIcons.mapPin),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _deliveryPin == null
                        ? 'Optional, helps the rider find you'
                        : 'Pin added',
                    style: context.tBody,
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final result = await Navigator.of(context).push<LatLng>(
                      MaterialPageRoute(
                        builder: (_) => MapPickerScreen(initial: _deliveryPin),
                      ),
                    );
                    if (result != null && mounted) {
                      setState(() => _deliveryPin = result);
                    }
                  },
                  child: Text(_deliveryPin == null ? 'Pin location' : 'Change'),
                ),
                if (_deliveryPin != null)
                  TextButton(
                    onPressed: () => setState(() => _deliveryPin = null),
                    child: const Text('Remove'),
                  ),
              ],
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _saveAddress,
            onChanged: (value) => setState(() => _saveAddress = value ?? false),
            title: const Text('Save this address'),
          ),
          const SectionHeader('Date and time'),
          FilterBar(
            options: _days,
            selected: _day,
            onChanged: (i) => setState(() => _day = i),
          ),
          const SizedBox(height: 8),
          if (_slots.isEmpty)
            AppCard(
              child: Text(
                'The station is closed all day on this date.',
                style: context.tBody,
              ),
            )
          else
            FilterBar(
              options: _slots,
              selected: _slot,
              onChanged: (i) => setState(() => _slot = i),
            ),
          const SectionHeader('Payment method'),
          ChoiceTile(
            title: 'Cash on delivery',
            selected: _payment == PaymentMethod.cash,
            onTap: () => setState(() => _payment = PaymentMethod.cash),
          ),
          ChoiceTile(
            title: 'GCash',
            selected: _payment == PaymentMethod.gcash,
            onTap: () => setState(() => _payment = PaymentMethod.gcash),
          ),
          const SectionHeader('Summary'),
          AppCard(
            child: Column(
              children: [
                InfoRow('$_qty × ${_product.name}', peso(_subtotal)),
                InfoRow('Delivery fee', _fee == 0 ? 'Free' : peso(_fee)),
                const Divider(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Total',
                        style: context.tTitle.copyWith(fontSize: 16),
                      ),
                    ),
                    Text(
                      peso(_subtotal + _fee),
                      style: context.tTitle.copyWith(
                        fontSize: 20,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: CustomButton(
            label: 'Place order',
            onPressed: _placeOrder,
            isLoading: _submitting,
          ),
        ),
      ),
    );
  }
}