import 'package:flutter/material.dart';

import '../hotels/hotel.dart';
import '../hotels/hotel_repository.dart';

class OwnerHotels extends StatefulWidget {
  const OwnerHotels({super.key, required this.repository});

  final HotelRepository repository;

  @override
  State<OwnerHotels> createState() => _OwnerHotelsState();
}

class _OwnerHotelsState extends State<OwnerHotels> {
  late final _hotels = widget.repository.watchOwnedHotels();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Hotel>>(
    stream: _hotels,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Text('No se pudieron cargar tus hoteles.');
      }
      final hotels = snapshot.data;
      if (hotels == null) {
        return const Center(child: CircularProgressIndicator());
      }
      if (hotels.isEmpty) return const Text('Aún no has publicado hoteles.');

      return Column(
        children: [
          for (final hotel in hotels)
            Card(
              child: ListTile(
                title: Text(hotel.name),
                subtitle: const Text('Ver reservas'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _HotelBookings(
                      hotel: hotel,
                      bookings: widget.repository.watchHotelBookings(hotel),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _HotelBookings extends StatelessWidget {
  const _HotelBookings({required this.hotel, required this.bookings});

  final Hotel hotel;
  final Stream<List<HotelBooking>> bookings;

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context).formatCompactDate;
    return Scaffold(
      appBar: AppBar(title: Text('Reservas de ${hotel.name}')),
      body: StreamBuilder<List<HotelBooking>>(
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
              child: Text('Este hotel aún no tiene reservas.'),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(20),
            itemCount: reservations.length,
            itemBuilder: (context, index) {
              final booking = reservations[index];
              return Card(
                child: ListTile(
                  title: Text('Folio: ${booking.id}'),
                  subtitle: Text(
                    'Llegada: ${format(booking.checkIn)}\n'
                    'Salida: ${format(booking.checkOut)}\n'
                    'Total: ${booking.total} MXN',
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
