import 'package:flutter/material.dart';

import '../hotels/hotel.dart';
import '../hotels/hotel_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/listing_card.dart';
import 'book_stay.dart';

// Detalle completo de un alojamiento: galería, amenidades, anfitrión, favoritos y botón para reservar.
class HotelDetail extends StatefulWidget {
  const HotelDetail({
    super.key,
    required this.hotel,
    required this.repository,
  });

  final Hotel hotel;
  final HotelRepository repository;

  @override
  State<HotelDetail> createState() => _HotelDetailState();
}

class _HotelDetailState extends State<HotelDetail> {
  int _photoIndex = 0;

  Future<void> _startBooking() async {
    final goToTrips = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            BookStay(hotel: widget.hotel, repository: widget.repository),
      ),
    );
    if (goToTrips == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _toggleFavorite() async {
    final id = widget.hotel.id;
    if (id == null) return;
    await widget.repository.toggleFavorite(id);
  }

  @override
  Widget build(BuildContext context) {
    final hotel = widget.hotel;
    final photos = hotel.imageUrls.isEmpty
        ? const <String?>[null]
        : hotel.imageUrls;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            actions: [
              if (hotel.id != null)
                StreamBuilder<Set<String>>(
                  stream: widget.repository.watchFavoriteIds(),
                  builder: (context, snapshot) {
                    final isFav = snapshot.data?.contains(hotel.id) ?? false;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: IconButton(
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.9),
                        ),
                        onPressed: _toggleFavorite,
                        icon: Icon(
                          isFav ? Icons.favorite : Icons.favorite_border,
                          color: isFav
                              ? AppTheme.brandWine
                              : AppTheme.brandDark,
                        ),
                      ),
                    );
                  },
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  photos.length == 1
                      ? PropertyPhoto(
                          imageUrl: photos.first,
                          propertyType: hotel.propertyType,
                        )
                      : PageView.builder(
                          itemCount: photos.length,
                          onPageChanged: (i) => setState(() => _photoIndex = i),
                          itemBuilder: (_, i) => PropertyPhoto(
                            imageUrl: photos[i],
                            propertyType: hotel.propertyType,
                          ),
                        ),
                  if (photos.length > 1)
                    Positioned(
                      right: 16,
                      bottom: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${_photoIndex + 1} / ${photos.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hotel.name,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 18),
                      const SizedBox(width: 4),
                      Text(
                        '${hotel.rating.toStringAsFixed(2)} · ${hotel.reviewCount} reseñas',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 8),
                      const Text('·'),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          hotel.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppTheme.brandWine.withValues(
                          alpha: 0.14,
                        ),
                        child: Icon(
                          hotel.propertyType.icon,
                          color: AppTheme.brandWine,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${hotel.propertyType.label} · Anfitrión: ${hotel.hostName}',
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              hotel.capacitySummary,
                              style: const TextStyle(
                                color: AppTheme.neutralGray,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(),
                  const Text(
                    'Acerca de este espacio',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    hotel.description,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      color: AppTheme.brandDark,
                    ),
                  ),
                  if (hotel.amenities.isNotEmpty) ...[
                    const Divider(),
                    const Text(
                      'Lo que ofrece este lugar',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final amenityId in hotel.amenities)
                          Builder(
                            builder: (_) {
                              final info = AvailableAmenities.infoFor(
                                amenityId,
                              );
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.surfaceSoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(info.$2, size: 18),
                                    const SizedBox(width: 8),
                                    Text(
                                      info.$1,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppTheme.borderLight)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${hotel.nightlyRate} MXN por noche',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      hotel.cleaningFee > 0
                          ? '+ ${hotel.cleaningFee} MXN limpieza'
                          : 'Cancelación flexible',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.neutralGray,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: _startBooking,
                child: const Text('Reservar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
