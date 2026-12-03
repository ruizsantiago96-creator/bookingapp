import 'package:flutter/material.dart';

import '../hotels/hotel.dart';
import '../hotels/hotel_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/listing_card.dart';
import 'add_hotel.dart';

class OwnerHotels extends StatefulWidget {
  const OwnerHotels({super.key, required this.repository, this.onAddHotel});

  final HotelRepository repository;
  final VoidCallback? onAddHotel;

  @override
  State<OwnerHotels> createState() => _OwnerHotelsState();
}

class _OwnerHotelsState extends State<OwnerHotels> {
  late final _hotels = widget.repository.watchOwnedHotels();

  Future<void> _editHotel(Hotel hotel) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            AddHotel(repository: widget.repository, existingHotel: hotel),
      ),
    );
    if (!mounted || saved != true) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Anuncio actualizado.')));
  }

  Future<void> _deleteHotel(Hotel hotel) async {
    final id = hotel.id;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar anuncio?'),
        content: Text('Se eliminará "${hotel.name}" de tu catálogo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await widget.repository.deleteHotel(id);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: StreamBuilder<List<Hotel>>(
        stream: _hotels,
        builder: (context, snapshot) {
          final hotels = snapshot.data;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mis alojamientos',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Administra tus casas tipo Airbnb y hoteles publicados.',
                          style: TextStyle(color: AppTheme.neutralGray),
                        ),
                      ],
                    ),
                  ),
                  if (widget.onAddHotel != null)
                    FilledButton.icon(
                      onPressed: widget.onAddHotel,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Agregar hotel'),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              if (snapshot.hasError)
                const Text('No se pudieron cargar tus alojamientos.')
              else if (hotels == null)
                const Center(child: CircularProgressIndicator())
              else if (hotels.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Column(
                    children: [
                      Icon(
                        Icons.maps_home_work_outlined,
                        size: 40,
                        color: AppTheme.neutralGray,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Aún no has publicado alojamientos.',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Publica tu primera casa o habitación de hotel para empezar a recibir reservas.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.neutralGray),
                      ),
                    ],
                  ),
                )
              else
                for (final hotel in hotels) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              PropertyPhoto(
                                imageUrl: hotel.imageUrls.isNotEmpty
                                    ? hotel.imageUrls.first
                                    : null,
                                propertyType: hotel.propertyType,
                                width: 76,
                                height: 76,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      hotel.propertyType.label,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.brandWine,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      hotel.name,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      '${hotel.location} · ${hotel.nightlyRate} MXN / noche',
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        color: AppTheme.neutralGray,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 22),
                          Wrap(
                            spacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: () => _editHotel(hotel),
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                label: const Text('Editar anuncio'),
                              ),
                              TextButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => HotelBookingsScreen(
                                      hotel: hotel,
                                      bookings: widget.repository
                                          .watchHotelBookings(hotel),
                                      unavailableDays: widget.repository
                                          .watchUnavailableDays(hotel),
                                    ),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.calendar_month_outlined,
                                  size: 18,
                                ),
                                label: const Text('Ver reservas'),
                              ),
                              IconButton(
                                tooltip: 'Eliminar',
                                onPressed: () => _deleteHotel(hotel),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
            ],
          );
        },
      ),
    );
  }
}

class OwnerAllBookingsPage extends StatelessWidget {
  const OwnerAllBookingsPage({super.key, required this.repository});

  final HotelRepository repository;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: StreamBuilder<List<Hotel>>(
        stream: repository.watchOwnedHotels(),
        builder: (context, snapshot) {
          final hotels = snapshot.data ?? const <Hotel>[];
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 8),
              Text(
                'Reservas recibidas',
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              const Text(
                'Toca cualquiera de tus propiedades para revisar folios, llegadas e ingresos.',
                style: TextStyle(color: AppTheme.neutralGray),
              ),
              const SizedBox(height: 20),
              if (hotels.isEmpty)
                const Text('Publica un alojamiento para ver sus reservas aquí.')
              else
                for (final hotel in hotels) ...[
                  Card(
                    child: ListTile(
                      leading: Icon(
                        hotel.propertyType.icon,
                        color: AppTheme.brandWine,
                      ),
                      title: Text(
                        hotel.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(hotel.location),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => HotelBookingsScreen(
                            hotel: hotel,
                            bookings: repository.watchHotelBookings(hotel),
                            unavailableDays: repository.watchUnavailableDays(
                              hotel,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          );
        },
      ),
    );
  }
}

class HotelBookingsScreen extends StatelessWidget {
  const HotelBookingsScreen({
    super.key,
    required this.hotel,
    required this.bookings,
    required this.unavailableDays,
  });

  final Hotel hotel;
  final Stream<List<HotelBooking>> bookings;
  final Stream<Set<int>> unavailableDays;

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context).formatCompactDate;
    return Scaffold(
      appBar: AppBar(title: Text('Reservas de ${hotel.name}')),
      body: Column(
        children: [
          _ListingAvailability(unavailableDays: unavailableDays),
          Expanded(
            child: StreamBuilder<List<HotelBooking>>(
              stream: bookings,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('No se pudieron cargar las reservas.'),
                  );
                }
                final reservations = snapshot.data;
                if (reservations == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (reservations.isEmpty) {
                  return const Center(
                    child: Text('Este alojamiento aún no tiene reservas.'),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: reservations.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final booking = reservations[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Folio: ${booking.id}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: booking.isCancelled
                                        ? Colors.grey.shade200
                                        : Colors.green.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    booking.isCancelled
                                        ? 'Cancelada'
                                        : 'Confirmada',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: booking.isCancelled
                                          ? AppTheme.neutralGray
                                          : Colors.green.shade800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Huésped: ${booking.guestName} (${booking.guestsCount} ${booking.guestsCount == 1 ? 'persona' : 'personas'})',
                            ),
                            Text(
                              'Llegada: ${format(booking.checkIn)} · Salida: ${format(booking.checkOut)}',
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Total: ${booking.total} MXN',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ListingAvailability extends StatefulWidget {
  const _ListingAvailability({required this.unavailableDays});

  final Stream<Set<int>> unavailableDays;

  @override
  State<_ListingAvailability> createState() => _ListingAvailabilityState();
}

class _ListingAvailabilityState extends State<_ListingAvailability> {
  DateTime _day = DateUtils.dateOnly(DateTime.now());

  Future<void> _chooseNight() async {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final day = await showDatePicker(
      context: context,
      initialDate: _day.isBefore(today) ? today : _day,
      firstDate: today,
      lastDate: DateTime(now.year, now.month, now.day + 365),
      helpText: 'Consultar disponibilidad',
    );
    if (mounted && day != null) setState(() => _day = day);
  }

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context).formatCompactDate;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Card(
        child: StreamBuilder<Set<int>>(
          stream: widget.unavailableDays,
          builder: (context, snapshot) {
            final days = snapshot.data;
            final label = snapshot.hasError
                ? 'No se pudo comprobar la disponibilidad.'
                : days == null
                ? 'Comprobando disponibilidad…'
                : days.contains(StayDates.calendarDay(_day))
                ? 'Sin disponibilidad'
                : 'Disponible';
            return ListTile(
              leading: const Icon(Icons.event_available_outlined),
              title: Text('Noche del ${format(_day)}'),
              subtitle: Semantics(liveRegion: true, child: Text(label)),
              trailing: TextButton(
                onPressed: _chooseNight,
                child: const Text('Cambiar fecha'),
              ),
            );
          },
        ),
      ),
    );
  }
}
