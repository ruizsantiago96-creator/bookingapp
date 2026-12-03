import 'dart:async';

import 'package:flutter/material.dart';

import '../hotels/hotel.dart';
import '../hotels/hotel_repository.dart';
import '../services/city_autocomplete_service.dart';
import '../theme/app_theme.dart';
import '../utils/local_image_picker.dart';
import '../widgets/listing_card.dart';

// Formulario para publicar un alojamiento nuevo o editar uno existente (incluye autocompletado de ciudades).
class AddHotel extends StatefulWidget {
  const AddHotel({super.key, required this.repository, this.existingHotel});

  final HotelRepository repository;
  final Hotel? existingHotel;

  @override
  State<AddHotel> createState() => _AddHotelState();
}

class _AddHotelState extends State<AddHotel> {
  static const _maxPhotos = 4;
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _location;
  late final TextEditingController _description;
  late final TextEditingController _rate;
  late final TextEditingController _cleaningFee;

  late PropertyType _propertyType;
  late int _maxGuests;
  late int _bedrooms;
  late int _beds;
  late int _bathrooms;
  late int _unitsAvailable;
  late Set<String> _amenities;
  late List<String> _photos;
  bool _saving = false;
  bool _pickingPhotos = false;
  Timer? _locationDebounce;
  List<String> _locationSuggestions = const [];
  bool _searchingLocation = false;
  String? _saveError;

  bool get _isEditing => widget.existingHotel != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingHotel;
    _name = TextEditingController(text: existing?.name ?? '');
    _location = TextEditingController(text: existing?.location ?? '');
    _description = TextEditingController(text: existing?.description ?? '');
    _rate = TextEditingController(
      text: existing != null ? '${existing.nightlyRate}' : '',
    );
    _cleaningFee = TextEditingController(
      text: existing != null && existing.cleaningFee > 0
          ? '${existing.cleaningFee}'
          : '0',
    );
    _propertyType = existing?.propertyType ?? PropertyType.house;
    _maxGuests = existing?.maxGuests ?? 4;
    _bedrooms = existing?.bedrooms ?? 2;
    _beds = existing?.beds ?? 2;
    _bathrooms = existing?.bathrooms ?? 1;
    _unitsAvailable = existing?.unitsAvailable ?? 1;
    _amenities = {
      ...(existing?.amenities ?? const ['wifi', 'ac']),
    };
    _photos = [...(existing?.imageUrls ?? const <String>[])];
  }

  @override
  void dispose() {
    _locationDebounce?.cancel();
    _name.dispose();
    _location.dispose();
    _description.dispose();
    _rate.dispose();
    _cleaningFee.dispose();
    super.dispose();
  }

  void _onLocationChanged(String value) {
    _locationDebounce?.cancel();
    final q = value.trim();
    if (q.length < 2) {
      setState(() {
        _locationSuggestions = const [];
        _searchingLocation = false;
      });
      return;
    }
    setState(() {
      _locationSuggestions = CityAutocompleteService.localMatches(q);
      _searchingLocation = true;
    });
    _locationDebounce = Timer(const Duration(milliseconds: 320), () async {
      final results = await CityAutocompleteService.search(q);
      if (!mounted || _location.text.trim() != q) return;
      setState(() {
        _locationSuggestions = results;
        _searchingLocation = false;
      });
    });
  }

  void _selectLocation(String value) {
    _locationDebounce?.cancel();
    setState(() {
      _location.text = value;
      _location.selection = TextSelection.collapsed(offset: value.length);
      _locationSuggestions = const [];
      _searchingLocation = false;
    });
  }

  Future<void> _pickImages({int? replaceIndex}) async {
    if (_pickingPhotos || _saving) return;
    final limit = replaceIndex == null ? _maxPhotos - _photos.length : 1;
    if (limit <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Puedes subir hasta 4 fotos por anuncio.'),
        ),
      );
      return;
    }

    setState(() => _pickingPhotos = true);
    try {
      final selected = await pickCompressedImages(
        allowMultiple: limit > 1,
        maxDimension: 480,
        limit: limit,
      );
      if (!mounted || selected.isEmpty) return;
      setState(() {
        if (replaceIndex == null) {
          _photos.addAll(selected);
        } else {
          _photos[replaceIndex] = selected.first;
        }
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo abrir la imagen seleccionada.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pickingPhotos = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _pickingPhotos) return;
    FocusScope.of(context).unfocus();
    final invalidFields = _form.currentState!.validateGranularly();
    if (invalidFields.isNotEmpty) {
      await Scrollable.ensureVisible(
        invalidFields.first.context,
        duration: const Duration(milliseconds: 220),
      );
      return;
    }
    setState(() {
      _saving = true;
      _saveError = null;
    });

    final hotel = Hotel(
      id: widget.existingHotel?.id,
      ownerId: widget.existingHotel?.ownerId,
      name: _name.text.trim(),
      location: _location.text.trim(),
      description: _description.text.trim(),
      nightlyRate: int.parse(_rate.text.trim(), radix: 10),
      cleaningFee: int.tryParse(_cleaningFee.text.trim(), radix: 10) ?? 0,
      propertyType: _propertyType,
      maxGuests: _maxGuests,
      bedrooms: _bedrooms,
      beds: _beds,
      bathrooms: _bathrooms,
      unitsAvailable: _propertyType.isHotelType ? _unitsAvailable : 1,
      amenities: _amenities.toList(),
      imageUrls: List.of(_photos),
    );

    try {
      if (widget.existingHotel case final existing?) {
        await widget.repository.updateHotel(
          hotel.copyWith(
            hostName: existing.hostName,
            rating: existing.rating,
            reviewCount: existing.reviewCount,
          ),
        );
      } else {
        await widget.repository.addHotel(hotel);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = 'No se pudo guardar el alojamiento.';
      });
    }
  }

  Widget _counterRow(
    String label,
    int value,
    ValueChanged<int> onChanged, {
    int min = 1,
    int max = 30,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppTheme.brandDark,
              ),
            ),
          ),
          Row(
            children: [
              IconButton.outlined(
                onPressed: !_saving && value > min
                    ? () => onChanged(value - 1)
                    : null,
                icon: const Icon(Icons.remove, size: 18),
              ),
              SizedBox(
                width: 38,
                child: Text(
                  '$value',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton.outlined(
                onPressed: !_saving && value < max
                    ? () => onChanged(value + 1)
                    : null,
                icon: const Icon(Icons.add, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isHotel = _propertyType.isHotelType;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar alojamiento' : 'Publicar alojamiento'),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_saveError case final error?)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ),
            FilledButton(
              onPressed: _saving || _pickingPhotos ? null : _save,
              child: Text(
                _saving
                    ? 'Guardando…'
                    : (_isEditing ? 'Guardar cambios' : 'Guardar hotel'),
              ),
            ),
          ],
        ),
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Fotos reales subidas desde el dispositivo
              const Text(
                'Fotos del alojamiento',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Sube hasta 4 fotos reales desde tu computadora o galería.',
                style: TextStyle(fontSize: 13.5, color: AppTheme.neutralGray),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickingPhotos || _saving ? null : _pickImages,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 20,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceSoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.borderLight, width: 1.4),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_pickingPhotos)
                        const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        )
                      else
                        const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 28,
                          color: AppTheme.brandWine,
                        ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          _pickingPhotos
                              ? 'Procesando imagen...'
                              : 'Subir fotos desde tu dispositivo',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.brandDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_photos.isNotEmpty) ...[
                const SizedBox(height: 14),
                SizedBox(
                  height: 112,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _photos.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      return Stack(
                        children: [
                          PropertyPhoto(
                            imageUrl: _photos[index],
                            propertyType: _propertyType,
                            width: 132,
                            height: 112,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          if (index == 0)
                            Positioned(
                              left: 8,
                              bottom: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'Portada',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Material(
                              color: Colors.black.withValues(alpha: 0.7),
                              shape: const CircleBorder(),
                              child: PopupMenuButton<_PhotoAction>(
                                tooltip: 'Opciones de foto ${index + 1}',
                                enabled: !_saving && !_pickingPhotos,
                                icon: const Icon(
                                  Icons.more_horiz,
                                  color: Colors.white,
                                ),
                                onSelected: (action) {
                                  switch (action) {
                                    case _PhotoAction.cover:
                                      setState(
                                        () => _photos.insert(
                                          0,
                                          _photos.removeAt(index),
                                        ),
                                      );
                                    case _PhotoAction.replace:
                                      _pickImages(replaceIndex: index);
                                    case _PhotoAction.remove:
                                      setState(() => _photos.removeAt(index));
                                  }
                                },
                                itemBuilder: (_) => [
                                  if (index != 0)
                                    const PopupMenuItem(
                                      value: _PhotoAction.cover,
                                      child: Text('Usar como portada'),
                                    ),
                                  const PopupMenuItem(
                                    value: _PhotoAction.replace,
                                    child: Text('Reemplazar foto'),
                                  ),
                                  const PopupMenuItem(
                                    value: _PhotoAction.remove,
                                    child: Text('Quitar foto'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],

              const Divider(height: 36),

              // 2. Tipo de alojamiento con contraste limpio 100% legible
              const Text(
                '¿Qué tipo de alojamiento anuncias?',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final type in PropertyType.values)
                    _SelectableOptionPill(
                      label: type.label,
                      icon: type.icon,
                      selected: _propertyType == type,
                      onTap: _saving
                          ? null
                          : () => setState(() {
                              if (!_isEditing &&
                                  !_propertyType.isHotelType &&
                                  type.isHotelType &&
                                  _unitsAvailable < 2) {
                                _unitsAvailable = 5;
                              }
                              _propertyType = type;
                            }),
                    ),
                ],
              ),

              const SizedBox(height: 24),
              TextFormField(
                controller: _name,
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'Título del anuncio o nombre del hotel',
                ),
                maxLength: 120,
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Completa este campo.' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _location,
                enabled: !_saving,
                onChanged: _onLocationChanged,
                decoration: InputDecoration(
                  labelText: 'Ubicación (Ciudad, País)',
                  hintText: 'Ej. Cancún, México',
                  suffixIcon: _searchingLocation
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : (_location.text.isNotEmpty
                            ? IconButton(
                                onPressed: _saving
                                    ? null
                                    : () => _selectLocation(''),
                                icon: const Icon(Icons.clear, size: 18),
                              )
                            : const Icon(Icons.place_outlined)),
                ),
                maxLength: 160,
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Completa este campo.' : null,
              ),
              if (_locationSuggestions.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderLight),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < _locationSuggestions.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.location_on_outlined,
                            size: 18,
                            color: AppTheme.brandWine,
                          ),
                          title: Text(
                            _locationSuggestions[i],
                            style: const TextStyle(fontSize: 13.5),
                          ),
                          onTap: () =>
                              _selectLocation(_locationSuggestions[i]),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _description,
                enabled: !_saving,
                decoration: const InputDecoration(labelText: 'Descripción'),
                maxLength: 2000,
                maxLines: 4,
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Completa este campo.' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _rate,
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'Precio por noche (MXN)',
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  final price = int.tryParse((value ?? '').trim(), radix: 10);
                  if (price == null || price < 1 || price > 1000000) {
                    return 'Ingresa un precio entero entre 1 y 1,000,000.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _cleaningFee,
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'Tarifa de limpieza opcional (MXN)',
                ),
                keyboardType: TextInputType.number,
                validator: (value) {
                  final text = (value ?? '').trim();
                  final fee = int.tryParse(text, radix: 10);
                  return text.isNotEmpty && (fee == null || fee < 0)
                      ? 'Ingresa una tarifa entera de 0 o más.'
                      : null;
                },
              ),

              const Divider(height: 36),
              Text(
                isHotel
                    ? 'Inventario y capacidad del hotel'
                    : 'Capacidad de la propiedad',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.borderLight),
                ),
                child: Column(
                  children: [
                    if (isHotel)
                      _counterRow(
                        'Habitaciones disponibles por noche',
                        _unitsAvailable,
                        (v) => setState(() => _unitsAvailable = v),
                        max: 100,
                      ),
                    _counterRow(
                      isHotel
                          ? 'Huéspedes por habitación'
                          : 'Huéspedes máximos',
                      _maxGuests,
                      (v) => setState(() => _maxGuests = v),
                    ),
                    if (!isHotel)
                      _counterRow(
                        'Recámaras',
                        _bedrooms,
                        (v) => setState(() => _bedrooms = v),
                      ),
                    _counterRow(
                      'Camas',
                      _beds,
                      (v) => setState(() => _beds = v),
                    ),
                    _counterRow(
                      'Baños',
                      _bathrooms,
                      (v) => setState(() => _bathrooms = v),
                    ),
                  ],
                ),
              ),

              const Divider(height: 36),
              const Text(
                'Amenidades',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Selecciona todo lo que incluye tu estancia.',
                style: TextStyle(fontSize: 13.5, color: AppTheme.neutralGray),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final item in AvailableAmenities.catalog)
                    _SelectableOptionPill(
                      label: item.$2,
                      icon: item.$3,
                      selected: _amenities.contains(item.$1),
                      onTap: _saving
                          ? null
                          : () => setState(() {
                              if (_amenities.contains(item.$1)) {
                                _amenities.remove(item.$1);
                              } else {
                                _amenities.add(item.$1);
                              }
                            }),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _PhotoAction { cover, replace, remove }

class _SelectableOptionPill extends StatelessWidget {
  const _SelectableOptionPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? AppTheme.brandDark : Colors.white;
    final fg = selected ? Colors.white : AppTheme.brandDark;
    final border = selected ? AppTheme.brandDark : AppTheme.borderLight;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: 1.3),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
