import 'package:flutter/material.dart';

// Tipos de alojamiento disponibles en la app (Casa, Depa, Cabaña, Playa, Hotel, Boutique).
enum PropertyType {
  house(
    label: 'Casa entera',
    shortLabel: 'Casas',
    icon: Icons.home_work_outlined,
    isHotelType: false,
  ),
  apartment(
    label: 'Departamento',
    shortLabel: 'Depas',
    icon: Icons.apartment_outlined,
    isHotelType: false,
  ),
  cabin(
    label: 'Cabaña',
    shortLabel: 'Cabañas',
    icon: Icons.cabin_outlined,
    isHotelType: false,
  ),
  beachfront(
    label: 'Frente a la playa',
    shortLabel: 'Playa',
    icon: Icons.beach_access_outlined,
    isHotelType: false,
  ),
  hotel(
    label: 'Hotel',
    shortLabel: 'Hoteles',
    icon: Icons.hotel_outlined,
    isHotelType: true,
  ),
  boutiqueHotel(
    label: 'Hotel boutique',
    shortLabel: 'Boutique',
    icon: Icons.villa_outlined,
    isHotelType: true,
  );

  const PropertyType({
    required this.label,
    required this.shortLabel,
    required this.icon,
    required this.isHotelType,
  });

  final String label;
  final String shortLabel;
  final IconData icon;
  final bool isHotelType;

  static PropertyType fromName(String? value) {
    for (final item in PropertyType.values) {
      if (item.name == value) return item;
    }
    return PropertyType.hotel;
  }
}

// Catálogo fijo de amenidades (Wi-Fi, alberca, A/C, etc.) con su ícono y texto.
class AvailableAmenities {
  static const List<(String id, String label, IconData icon)> catalog = [
    ('wifi', 'Wi‑Fi rápido', Icons.wifi),
    ('pool', 'Alberca', Icons.pool_outlined),
    ('ac', 'Aire acondicionado', Icons.ac_unit_outlined),
    ('kitchen', 'Cocina equipada', Icons.kitchen_outlined),
    ('parking', 'Estacionamiento gratis', Icons.directions_car_outlined),
    ('pets', 'Acepta mascotas', Icons.pets_outlined),
    ('breakfast', 'Desayuno incluido', Icons.free_breakfast_outlined),
    ('front_desk', 'Recepción 24 h', Icons.room_service_outlined),
    ('workspace', 'Zona de trabajo', Icons.laptop_mac_outlined),
    ('tv', 'Smart TV', Icons.tv_outlined),
  ];

  static (String label, IconData icon) infoFor(String id) {
    for (final entry in catalog) {
      if (entry.$1 == id) return (entry.$2, entry.$3);
    }
    return (id, Icons.check_circle_outline);
  }
}

// Modelo principal de un alojamiento: representa cada documento de la colección "hotels".
class Hotel {
  const Hotel({
    this.id,
    this.ownerId,
    this.hostName = 'Anfitrión verificado',
    required this.name,
    required this.location,
    required this.description,
    required this.nightlyRate,
    this.cleaningFee = 0,
    this.propertyType = PropertyType.hotel,
    this.maxGuests = 2,
    this.bedrooms = 1,
    this.beds = 1,
    this.bathrooms = 1,
    this.unitsAvailable = 1,
    this.amenities = const ['wifi', 'ac'],
    this.imageUrls = const [],
    this.rating = 4.85,
    this.reviewCount = 12,
  });

  final String? id;
  final String? ownerId;
  final String hostName;
  final String name;
  final String location;
  final String description;
  final int nightlyRate;
  final int cleaningFee;
  final PropertyType propertyType;
  final int maxGuests;
  final int bedrooms;
  final int beds;
  final int bathrooms;

  /// Para casas/depas tipo Airbnb suele ser 1 (propiedad completa).
  /// Para hoteles representa la cantidad de habitaciones disponibles por noche.
  final int unitsAvailable;
  final List<String> amenities;
  final List<String> imageUrls;
  final double rating;
  final int reviewCount;

  bool get isEntirePlace => !propertyType.isHotelType;

  String get capacitySummary {
    if (propertyType.isHotelType) {
      final roomsLabel = unitsAvailable == 1
          ? '1 habitación'
          : '$unitsAvailable habitaciones';
      return 'Hasta $maxGuests huéspedes · $roomsLabel · $beds ${beds == 1 ? 'cama' : 'camas'}';
    }
    return '$maxGuests ${maxGuests == 1 ? 'huésped' : 'huéspedes'} · '
        '$bedrooms ${bedrooms == 1 ? 'recámara' : 'recámaras'} · '
        '$beds ${beds == 1 ? 'cama' : 'camas'} · '
        '$bathrooms ${bathrooms == 1 ? 'baño' : 'baños'}';
  }

  Hotel copyWith({
    String? id,
    String? ownerId,
    String? hostName,
    String? name,
    String? location,
    String? description,
    int? nightlyRate,
    int? cleaningFee,
    PropertyType? propertyType,
    int? maxGuests,
    int? bedrooms,
    int? beds,
    int? bathrooms,
    int? unitsAvailable,
    List<String>? amenities,
    List<String>? imageUrls,
    double? rating,
    int? reviewCount,
  }) {
    return Hotel(
      id: id ?? this.id,
      ownerId: ownerId ?? this.ownerId,
      hostName: hostName ?? this.hostName,
      name: name ?? this.name,
      location: location ?? this.location,
      description: description ?? this.description,
      nightlyRate: nightlyRate ?? this.nightlyRate,
      cleaningFee: cleaningFee ?? this.cleaningFee,
      propertyType: propertyType ?? this.propertyType,
      maxGuests: maxGuests ?? this.maxGuests,
      bedrooms: bedrooms ?? this.bedrooms,
      beds: beds ?? this.beds,
      bathrooms: bathrooms ?? this.bathrooms,
      unitsAvailable: unitsAvailable ?? this.unitsAvailable,
      amenities: amenities ?? this.amenities,
      imageUrls: imageUrls ?? this.imageUrls,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
    );
  }
}
