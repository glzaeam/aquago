import 'product.dart';

class StationHours {
  const StationHours({
    required this.open,
    required this.close,
    required this.closed,
  });

  final String open;
  final String close;
  final bool closed;

  Map<String, dynamic> toJson() => {
    'open': open,
    'close': close,
    'closed': closed,
  };

  factory StationHours.fromJson(Map<String, dynamic>? json) => StationHours(
    open: (json?['open'] as String?) ?? '07:00',
    close: (json?['close'] as String?) ?? '19:00',
    closed: (json?['closed'] as bool?) ?? false,
  );
}

class StationProduct {
  const StationProduct({required this.price, required this.available});

  final int price;
  final bool available;

  Map<String, dynamic> toJson() => {'price': price, 'available': available};

  factory StationProduct.fromJson(Map<String, dynamic>? json) => StationProduct(
    price: (json?['price'] as num?)?.toInt() ?? 0,
    available: (json?['available'] as bool?) ?? true,
  );
}

class StationSettings {
  const StationSettings({
    required this.name,
    required this.address,
    required this.phone,
    required this.email,
    required this.hours,
    required this.products,
    required this.deliveryFee,
    required this.freeDeliveryMinGallons,
    this.latitude,
    this.longitude,
  });

  final String name;
  final String address;
  final String phone;
  final String email;
  final Map<String, StationHours> hours;
  final List<StationProduct> products;
  final int deliveryFee;
  final int freeDeliveryMinGallons;
  final double? latitude;
  final double? longitude;

  StationSettings copyWith({
    String? name,
    String? address,
    String? phone,
    String? email,
    Map<String, StationHours>? hours,
    List<StationProduct>? products,
    int? deliveryFee,
    int? freeDeliveryMinGallons,
    double? latitude,
    double? longitude,
  }) => StationSettings(
    name: name ?? this.name,
    address: address ?? this.address,
    phone: phone ?? this.phone,
    email: email ?? this.email,
    hours: hours ?? this.hours,
    products: products ?? this.products,
    deliveryFee: deliveryFee ?? this.deliveryFee,
    freeDeliveryMinGallons:
        freeDeliveryMinGallons ?? this.freeDeliveryMinGallons,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
  );

  factory StationSettings.safeDefaults() {
    final hours = <String, StationHours>{};
    for (final day in const ['mon', 'tue', 'wed', 'thu', 'fri', 'sat']) {
      hours[day] = const StationHours(
        open: '07:00',
        close: '19:00',
        closed: false,
      );
    }
    hours['sun'] = const StationHours(
      open: '07:00',
      close: '19:00',
      closed: true,
    );
    return StationSettings(
      name: 'BlueDrop Water Station',
      address: '',
      phone: '',
      email: '',
      hours: hours,
      products: [
        for (final product in kProducts)
          StationProduct(price: product.price, available: true),
      ],
      deliveryFee: kDeliveryFee,
      freeDeliveryMinGallons: kFreeDeliveryGallons,
      latitude: null,
      longitude: null,
    );
  }

  factory StationSettings.fromJson(Map<String, dynamic>? json) {
    final defaults = StationSettings.safeDefaults();
    if (json == null) return defaults;
    final rawHours = json['hours'] as Map<String, dynamic>? ?? {};
    final hours = <String, StationHours>{};
    for (final day in const ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun']) {
      final raw = rawHours[day];
      hours[day] = StationHours.fromJson(
        raw is Map ? Map<String, dynamic>.from(raw) : null,
      );
    }
    final rawProducts = json['products'] as List<dynamic>? ?? [];
    final products = <StationProduct>[];
    for (var i = 0; i < kProducts.length; i++) {
      final raw = i < rawProducts.length ? rawProducts[i] : null;
      products.add(
        StationProduct.fromJson(
          raw is Map ? Map<String, dynamic>.from(raw) : null,
        ),
      );
    }
    return StationSettings(
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? json['name'] as String
          : defaults.name,
      address: (json['address'] as String?) ?? '',
      phone: (json['phone'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      hours: hours,
      products: products,
      deliveryFee: (json['deliveryFee'] as num?)?.toInt() ?? kDeliveryFee,
      freeDeliveryMinGallons:
          (json['freeDeliveryMinGallons'] as num?)?.toInt() ??
          kFreeDeliveryGallons,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'address': address,
    'phone': phone,
    'email': email,
    'hours': hours.map((key, value) => MapEntry(key, value.toJson())),
    'products': products.map((value) => value.toJson()).toList(growable: false),
    'deliveryFee': deliveryFee,
    'freeDeliveryMinGallons': freeDeliveryMinGallons,
    if (latitude != null) 'latitude': latitude,
    if (longitude != null) 'longitude': longitude,
  };

  bool isOpenAt(DateTime time) {
    final days = const ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
    final hours = this.hours[days[time.weekday - 1]];
    if (hours == null || hours.closed) return false;
    final nowMinutes = time.hour * 60 + time.minute;
    int parse(String value) {
      final parts = value.split(':');
      return int.parse(parts[0]) * 60 + int.parse(parts[1]);
    }

    return nowMinutes >= parse(hours.open) && nowMinutes < parse(hours.close);
  }

  String hoursLabel(DateTime time) {
    final days = const ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
    final hours = this.hours[days[time.weekday - 1]];
    if (hours == null || hours.closed) return 'Closed';
    return '${hours.open}-${hours.close}';
  }
}
