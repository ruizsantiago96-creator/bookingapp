import 'package:flutter/material.dart';

import '../hotels/hotel.dart';
import '../theme/app_theme.dart';
import '../widgets/listing_card.dart';

// Pantalla de alojamientos guardados como favoritos por el huésped.
class FavoritesPage extends StatelessWidget {
  const FavoritesPage({
    super.key,
    required this.hotelsStream,
    required this.favoritesStream,
    required this.onOpenHotel,
    required this.onToggleFavorite,
  });

  final Stream<List<Hotel>> hotelsStream;
  final Stream<Set<String>> favoritesStream;
  final ValueChanged<Hotel> onOpenHotel;
  final ValueChanged<Hotel> onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: StreamBuilder<Set<String>>(
        stream: favoritesStream,
        builder: (context, favSnap) {
          final favIds = favSnap.data ?? const <String>{};
          return StreamBuilder<List<Hotel>>(
            stream: hotelsStream,
            builder: (context, hotelSnap) {
              final allHotels = hotelSnap.data ?? const <Hotel>[];
              final saved = [
                for (final h in allHotels)
                  if (h.id != null && favIds.contains(h.id)) h,
              ];

              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const SizedBox(height: 8),
                  Text(
                    'Favoritos',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Tus casas y hoteles guardados para próximos viajes.',
                    style: TextStyle(color: AppTheme.neutralGray),
                  ),
                  const SizedBox(height: 24),
                  if (saved.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceSoft,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.favorite_border,
                            size: 42,
                            color: AppTheme.neutralGray,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Aún no tienes favoritos guardados',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Toca el corazón en cualquier casa u hotel mientras exploras para guardarlo aquí.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppTheme.neutralGray),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final hotel in saved) ...[
                      ListingCard(
                        hotel: hotel,
                        isFavorite: true,
                        onTap: () => onOpenHotel(hotel),
                        onToggleFavorite: () => onToggleFavorite(hotel),
                      ),
                      const SizedBox(height: 24),
                    ],
                ],
              );
            },
          );
        },
      ),
    );
  }
}
