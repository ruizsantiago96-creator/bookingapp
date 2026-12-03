import 'package:flutter/material.dart';

import '../hotels/hotel_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/listing_card.dart';

// Pestaña "Viajes": muestra las reservas activas/confirmadas del huésped y oculta las canceladas.
class TripsPage extends StatelessWidget {
  const TripsPage({
    super.key,
    required this.repository,
    required this.onExploreTap,
  });

  final HotelRepository repository;
  final VoidCallback onExploreTap;

  Future<void> _confirmCancel(
    BuildContext context,
    HotelBooking booking,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Cancelar esta reserva?'),
        content: Text(
          'Se liberarán las fechas en ${booking.hotelName.isEmpty ? 'el alojamiento' : booking.hotelName}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sí, cancelar'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;
    try {
      await repository.cancelBooking(booking);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Reserva cancelada.',
            ),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo cancelar la reserva.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context).formatCompactDate;

    return SafeArea(
      child: StreamBuilder<List<HotelBooking>>(
        stream: repository.watchGuestBookings(),
        builder: (context, snapshot) {
          final bookings = (snapshot.data ?? const <HotelBooking>[])
              .where((booking) => !booking.isCancelled)
              .toList(growable: false);
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 8),
              Text(
                'Viajes',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Consulta tus próximas estancias, folios y detalles de llegada.',
                style: TextStyle(color: AppTheme.neutralGray),
              ),
              const SizedBox(height: 24),
              if (snapshot.hasError)
                const Text('No se pudieron cargar tus reservas de Firebase.')
              else if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData)
                const Center(child: CircularProgressIndicator())
              else if (bookings.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.flight_takeoff_rounded,
                        size: 36,
                        color: AppTheme.brandDark,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Todavía no tienes viajes reservados',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Es hora de elegir tu próxima casa o habitación de hotel.',
                        style: TextStyle(color: AppTheme.neutralGray),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: onExploreTap,
                        child: const Text('Empezar a explorar'),
                      ),
                    ],
                  ),
                )
              else
                for (final booking in bookings) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              PropertyPhoto(
                                imageUrl: booking.imageUrl,
                                propertyType: booking.propertyType,
                                width: 78,
                                height: 78,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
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
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: booking.isCancelled
                                              ? AppTheme.neutralGray
                                              : Colors.green.shade800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      booking.hotelName.isEmpty
                                          ? 'Estancia reservada'
                                          : booking.hotelName,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    if (booking.hotelLocation.isNotEmpty)
                                      Text(
                                        booking.hotelLocation,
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
                          const Divider(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${format(booking.checkIn)} – ${format(booking.checkOut)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '${booking.guestsCount} ${booking.guestsCount == 1 ? 'huésped' : 'huéspedes'}',
                                style: const TextStyle(
                                  color: AppTheme.neutralGray,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Folio: ${booking.id}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.neutralGray,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'Total: ${booking.total} MXN',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          if (!booking.isCancelled &&
                              booking.paymentProvider != 'stripe') ...[
                            const SizedBox(height: 12),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () =>
                                    _confirmCancel(context, booking),
                                icon: const Icon(
                                  Icons.cancel_outlined,
                                  size: 18,
                                ),
                                label: const Text('Cancelar reserva'),
                              ),
                            ),
                          ],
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
