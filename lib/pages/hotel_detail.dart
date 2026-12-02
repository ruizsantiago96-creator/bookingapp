import 'package:flutter/material.dart';

import '../hotels/hotel.dart';
import '../hotels/hotel_repository.dart';
import 'book_stay.dart';

class HotelDetail extends StatelessWidget {
  const HotelDetail({super.key, required this.hotel, required this.repository});

  final Hotel hotel;
  final HotelRepository repository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalles del hotel')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(hotel.name, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(hotel.location),
          const SizedBox(height: 24),
          Text(
            '${hotel.nightlyRate} MXN por noche',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Text(hotel.description),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => BookStay(hotel: hotel, repository: repository),
              ),
            ),
            child: const Text('Reservar'),
          ),
        ],
      ),
    );
  }
}
