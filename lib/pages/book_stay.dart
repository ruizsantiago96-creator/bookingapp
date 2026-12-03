import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import '../hotels/hotel.dart';
import '../hotels/hotel_repository.dart';
import '../services/stripe_booking_sandbox.dart';
import '../theme/app_theme.dart';
import '../wallet/wallet_models.dart';
import 'wallet_page.dart';

// Pantalla de "Confirmar y reservar": selecciona fechas, huéspedes y abre Stripe Checkout para pagar.
class BookStay extends StatefulWidget {
  const BookStay({
    super.key,
    required this.hotel,
    required this.repository,
    this.initialRange,
    this.confirmationActionLabel = 'Ver en Mis Viajes',
  });

  final Hotel hotel;
  final HotelRepository repository;
  final DateTimeRange? initialRange;
  final String confirmationActionLabel;

  @override
  State<BookStay> createState() => _BookStayState();
}

class _BookStayState extends State<BookStay> {
  // Streams en tiempo real: días ya ocupados del hotel y saldo (si no se usa Stripe).
  late final Stream<Set<int>> _unavailableStream;
  late final Stream<WalletState> _walletStream;

  // Estado de la reserva que está armando el usuario en pantalla.
  Set<int> _unavailableDays = const <int>{}; // Días ocupados que no se pueden elegir.
  DateTimeRange? _range;                     // Rango visual de fechas elegidas.
  StayDates? _dates;                         // Fechas convertidas a días enteros UTC.
  int _guests = 1;                           // Cantidad de huéspedes seleccionados.
  String? _selectedCardId;                   // null => Pagar con Saldo de Billetera (modo legacy).
  String? _notice;                           // Mensaje de aviso o error mostrado en el banner rojo.
  String? _confirmation;                     // Folio confirmado cuando Stripe termina el pago.
  bool _saving = false;                      // true mientras hay una petición en curso (evita doble clic).

  // Estado del intento de pago actual con Stripe Checkout.
  String? _stripeAttemptId;                  // ID único del intento (evita cobrar doble si reintenta).
  Uri? _stripeCheckoutUrl;                   // Link de checkout.stripe.com que abre la pasarela.
  int? _stripeAmount;                        // Monto en centavos que devolvió el backend.
  StreamSubscription<String?>? _stripeUpdates; // Suscripción que vigila cuándo se confirma el pago.

  // Bloquea cambiar fechas/huéspedes mientras ya hay un pago en proceso.
  bool get _editingLocked => _saving || _stripeAttemptId != null;

  @override
  void initState() {
    super.initState();
    // Se ejecuta 1 sola vez al abrir esta pantalla:
    // 1. Escucha en tiempo real las noches ocupadas del hotel en Firestore.
    _unavailableStream = widget.repository.watchUnavailableDays(widget.hotel);
    // 2. Si Stripe está activo no necesitamos leer la billetera antigua.
    _walletStream = StripeBookingSandbox.enabled
        ? Stream.value(const WalletState())
        : widget.repository.watchWallet();
    // 3. Si venimos desde una propuesta del asistente IA, precargamos sus fechas.
    final initial = widget.initialRange;
    if (initial != null &&
        !initial.start.isBefore(DateUtils.dateOnly(DateTime.now()))) {
      _dates = StayDates(initial.start, initial.end);
      _range = initial;
    }
  }

  @override
  void dispose() {
    // Al cerrar la pantalla cancelamos el listener de Stripe para no fugar memoria.
    unawaited(_stripeUpdates?.cancel());
    super.dispose();
  }

  // Reacciona cada vez que el backend reporta un cambio de estado del pago en Stripe.
  void _applyStripeStatus(String? status, String checkoutId) {
    if (!mounted) return;
    switch (status) {
      case 'confirmed':
        // Pago exitoso: guardamos el folio para mostrar la pantalla de confirmación.
        setState(() => _confirmation = checkoutId);
      case 'expired':
      case 'failed':
        // Pago expirado o fallido: limpiamos el intento para que pueda volver a intentar.
        setState(() {
          _stripeAttemptId = null;
          _stripeCheckoutUrl = null;
          _stripeAmount = null;
          _notice = status == 'expired'
              ? 'El pago expiró. Puedes iniciar otro.'
              : 'El pago de prueba no se completó.';
        });
    }
  }

  // Paso principal al tocar "Preparar pago de prueba":
  // 1. Pide al backend en Vercel crear la sesión de Stripe Checkout.
  // 2. Guarda el link (checkoutUrl) para abrir Stripe.
  // 3. Empieza a escuchar el estado del pago hasta que Stripe confirme.
  Future<void> _startStripeCheckout() async {
    final dates = _dates;
    final hotelId = widget.hotel.id;
    if (_saving || dates == null || hotelId == null) return;
    setState(() {
      _saving = true;
      _notice = null;
      // Genera un attemptId único si aún no había uno activo (idempotencia).
      _stripeAttemptId ??= StripeBookingSandbox.newAttemptId();
    });
    try {
      // Llama por HTTP POST al backend en Vercel (/api/create-checkout).
      final checkout = await StripeBookingSandbox.create(
        attemptId: _stripeAttemptId!,
        hotelId: hotelId,
        dates: dates,
        guests: _guests,
      );
      if (!mounted) return;
      await _stripeUpdates?.cancel();
      if (!mounted) return;
      // Si el intento ya estaba confirmado/expirado de antes, aplicamos ese estado directo.
      if (checkout.status != 'pending_payment') {
        _applyStripeStatus(checkout.status, checkout.id);
        return;
      }
      // Guardamos el enlace de pago de Stripe para habilitar el botón "Abrir Stripe Checkout".
      setState(() {
        _stripeCheckoutUrl = checkout.url;
        _stripeAmount = checkout.amount;
        if (checkout.url == null) {
          _notice = 'Estamos esperando que Stripe confirme el estado del pago.';
        }
      });
      await _stripeUpdates?.cancel();
      if (!mounted) return;
      // Empieza a consultar /api/checkout-status cada 2 segundos hasta que cambie a confirmed.
      _stripeUpdates = StripeBookingSandbox.watchStatus(checkout.id).listen(
        (status) => _applyStripeStatus(status, checkout.id),
        onError: (Object error) {
          if (mounted) {
            setState(
              () => _notice = 'No se pudo verificar el estado del pago.',
            );
          }
        },
      );
    } on StripeCheckoutException catch (error) {
      // Errores controlados que devolvió nuestro backend en Vercel (400, 401, 409, 500).
      if (mounted) {
        setState(() {
          _stripeAttemptId = null;
          _notice = error.message;
        });
      }
    } on FirebaseFunctionsException catch (error) {
      if (!mounted) return;
      setState(() {
        if (error.code != 'unavailable' &&
            error.code != 'unknown' &&
            error.code != 'internal' &&
            error.code != 'deadline-exceeded') {
          _stripeAttemptId = null;
        }
        _notice = error.message ?? 'No se pudo preparar el pago de prueba.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'No se pudo preparar el pago de prueba.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openStripeCheckout(Uri url) async {
    if (!await StripeBookingSandbox.openCheckout(url) && mounted) {
      setState(() => _notice = 'No se pudo abrir Stripe Checkout.');
    }
  }

  bool _rangeHasSoldOutNight(StayDates dates, Set<int> soldOut) {
    for (var day = dates.startDay; day < dates.endDay; day++) {
      if (soldOut.contains(day)) return true;
    }
    return false;
  }

  bool _selectableDay(DateTime day, DateTime? start, DateTime? end) {
    final selectedDay = StayDates.calendarDay(day);
    if (start == null ||
        !day.isAfter(start) ||
        (end != null && !DateUtils.isSameDay(day, end))) {
      return !_unavailableDays.contains(selectedDay);
    }
    final startDay = StayDates.calendarDay(start);
    if (selectedDay - startDay > StayDates.maxNights) return false;
    for (var night = startDay; night < selectedDay; night++) {
      if (_unavailableDays.contains(night)) return false;
    }
    return true;
  }

  Future<void> _openWalletModal() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Tu Billetera')),
          body: WalletPage(
            repository: widget.repository,
            walletStream: widget.repository.watchWallet(),
          ),
        ),
      ),
    );
  }

  Future<void> _chooseDates() async {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final lastDate = DateTime(now.year, now.month, now.day + 365);
    final currentRange = _range;
    final currentDates = _dates;
    final canRestoreRange =
        currentRange != null &&
        currentDates != null &&
        !currentRange.start.isBefore(today) &&
        !currentRange.end.isAfter(lastDate) &&
        !_rangeHasSoldOutNight(currentDates, _unavailableDays);
    final range = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: lastDate,
      initialDateRange: canRestoreRange ? currentRange : null,
      selectableDayPredicate: _selectableDay,
      helpText: 'Selecciona tus fechas de llegada y salida',
      saveText: 'Elegir fechas',
      confirmText: 'Elegir fechas',
    );
    if (!mounted || range == null) return;

    setState(() {
      _range = range;
      try {
        final parsed = StayDates(range.start, range.end);
        if (_rangeHasSoldOutNight(parsed, _unavailableDays)) {
          _dates = null;
          _notice = 'Tu selección incluye noches sin disponibilidad. Elige otro rango.';
        } else {
          _dates = parsed;
          _notice = null;
        }
      } on ArgumentError {
        _dates = null;
        _notice = 'Elige entre 1 y ${StayDates.maxNights} noches.';
      }
    });
  }

  Future<void> _book(WalletState wallet) async {
    final dates = _dates;
    if (dates == null || _saving || _confirmation != null) return;
    if (_rangeHasSoldOutNight(dates, _unavailableDays)) {
      setState(() => _notice = 'Hay noches ocupadas. Elige otras fechas.');
      return;
    }
    if (_range!.start.isBefore(DateUtils.dateOnly(DateTime.now()))) {
      setState(() {
        _dates = null;
        _notice = 'La fecha de llegada ya pasó. Elige nuevas fechas.';
      });
      return;
    }

    SavedCard? chosenCard;
    if (_selectedCardId != null) {
      for (final c in wallet.cards) {
        if (c.id == _selectedCardId) {
          chosenCard = c;
          break;
        }
      }
    }

    setState(() {
      _saving = true;
      _notice = null;
    });
    try {
      final reference = await widget.repository.bookStay(
        widget.hotel,
        dates,
        guests: _guests,
        paymentCard: chosenCard,
      );
      if (mounted) setState(() => _confirmation = reference);
    } on WalletException catch (e) {
      if (mounted) {
        setState(() => _notice = e.message);
      }
    } on StayUnavailable {
      if (mounted) {
        setState(() => _notice = 'Hay noches ocupadas. Elige otras fechas.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'No se pudo confirmar la reserva.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final range = _range;
    final dates = _dates;
    final format = MaterialLocalizations.of(context).formatCompactDate;
    final maxGuests = widget.hotel.maxGuests < 1 ? 1 : widget.hotel.maxGuests;

    final subtotal = dates != null
        ? dates.nightCount * widget.hotel.nightlyRate
        : 0;
    final cleaning = dates != null ? widget.hotel.cleaningFee : 0;
    final serviceFee = dates != null ? (subtotal * 0.08).round() : 0;
    final total = subtotal + cleaning + serviceFee;

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Confirmar y reservar')),
        body: StreamBuilder<WalletState>(
          stream: _walletStream,
          builder: (context, walletSnap) {
            final wallet = walletSnap.data ?? const WalletState();
            return StreamBuilder<Set<int>>(
              stream: _unavailableStream,
              builder: (context, snap) {
                _unavailableDays = snap.data ?? const <int>{};
                final availabilityReady = snap.hasData && !snap.hasError;
                final occupied =
                    dates != null &&
                    _rangeHasSoldOutNight(dates, _unavailableDays);
                final availabilityLabel = _stripeAttemptId != null
                    ? 'Esperando la confirmación de Stripe.'
                    : snap.hasError
                    ? 'No se pudo comprobar la disponibilidad.'
                    : !availabilityReady
                    ? 'Comprobando disponibilidad…'
                    : dates == null
                    ? null
                    : occupied
                    ? 'Hay noches ocupadas. Elige otras fechas.'
                    : 'Disponible en las fechas seleccionadas.';
                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.hotel.propertyType.label,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.neutralGray,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.hotel.name,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.hotel.location,
                              style: const TextStyle(
                                color: AppTheme.neutralGray,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    if (_confirmation case final reference?) ...[
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: Colors.green.shade700,
                                  size: 28,
                                ),
                                const SizedBox(width: 10),
                                const Text(
                                  'Reserva confirmada',
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Folio: $reference',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (range != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Estancia: ${format(range.start)} – ${format(range.end)} · $_guests ${_guests == 1 ? 'huésped' : 'huéspedes'}',
                              ),
                            ],
                            const SizedBox(height: 18),
                            FilledButton.icon(
                              onPressed: () => Navigator.of(context).pop(true),
                              icon: const Icon(Icons.luggage_outlined),
                              label: Text(widget.confirmationActionLabel),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      const Text(
                        'Tu viaje',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Fechas',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  range == null
                                      ? 'Selecciona llegada y salida'
                                      : '${format(range.start)} – ${format(range.end)}',
                                  style: const TextStyle(
                                    color: AppTheme.neutralGray,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton(
                            onPressed: _editingLocked || !availabilityReady
                                ? null
                                : _chooseDates,
                            child: const Text('Elegir fechas'),
                          ),
                        ],
                      ),
                      if (availabilityLabel != null) ...[
                        const SizedBox(height: 8),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            availabilityLabel,
                            style: TextStyle(
                              color: snap.hasError || occupied
                                  ? Theme.of(context).colorScheme.error
                                  : AppTheme.neutralGray,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Huéspedes',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                'Máximo $maxGuests en este espacio',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.neutralGray,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              IconButton.outlined(
                                onPressed: !_editingLocked && _guests > 1
                                    ? () => setState(() => _guests--)
                                    : null,
                                icon: const Icon(Icons.remove, size: 18),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                child: Text(
                                  '$_guests',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              IconButton.outlined(
                                onPressed:
                                    !_editingLocked && _guests < maxGuests
                                    ? () => setState(() => _guests++)
                                    : null,
                                icon: const Icon(Icons.add, size: 18),
                              ),
                            ],
                          ),
                        ],
                      ),

                      if (dates != null) ...[
                        const Divider(height: 32),
                        const Text(
                          'Desglose del precio',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('${dates.nightCount} noches · $subtotal MXN'),
                            Text('$subtotal MXN'),
                          ],
                        ),
                        if (cleaning > 0) ...[
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Tarifa de limpieza'),
                              Text('$cleaning MXN'),
                            ],
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Comisión de servicio'),
                            Text('$serviceFee MXN'),
                          ],
                        ),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total (MXN)',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '$total MXN',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ],

                      const Divider(height: 32),
                      if (StripeBookingSandbox.enabled) ...[
                        const Text('Stripe Checkout · Pago de prueba'),
                        if (_stripeAmount case final amount?)
                          Text(
                            'Total en Stripe: ${(amount / 100).toStringAsFixed(2)} MXN',
                          ),
                      ] else ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Pagar con',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _saving ? null : _openWalletModal,
                              icon: const Icon(
                                Icons.account_balance_wallet_outlined,
                                size: 18,
                              ),
                              label: const Text('Recargar / Tarjetas'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        _PaymentOptionTile(
                          icon: Icons.account_balance_wallet_rounded,
                          title: 'Saldo en Billetera',
                          subtitle: 'Disponible: ${wallet.balance} MXN',
                          selected: _selectedCardId == null,
                          onTap: _saving
                              ? null
                              : () => setState(() => _selectedCardId = null),
                        ),
                        for (final card in wallet.cards) ...[
                          const SizedBox(height: 8),
                          _PaymentOptionTile(
                            icon: Icons.credit_card_rounded,
                            title: '${card.brand} •••• ${card.last4}',
                            subtitle:
                                '${card.holderName} · Vence ${card.expiry}',
                            selected: _selectedCardId == card.id,
                            onTap: _saving
                                ? null
                                : () =>
                                      setState(() => _selectedCardId = card.id),
                          ),
                        ],
                      ],

                      if (_notice != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.errorContainer
                                .withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _notice!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      if (_stripeCheckoutUrl case final url?)
                        FilledButton(
                          onPressed: () => _openStripeCheckout(url),
                          child: const Text('Abrir Stripe Checkout'),
                        )
                      else
                        FilledButton(
                          onPressed:
                              _saving ||
                                  dates == null ||
                                  !availabilityReady ||
                                  (occupied && _stripeAttemptId == null)
                              ? null
                              : StripeBookingSandbox.enabled
                              ? _startStripeCheckout
                              : () => _book(wallet),
                          child: Text(
                            _saving
                                ? 'Confirmando…'
                                : StripeBookingSandbox.enabled
                                ? 'Preparar pago de prueba'
                                : 'Confirmar reserva',
                          ),
                        ),
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _PaymentOptionTile extends StatelessWidget {
  const _PaymentOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.brandDark : AppTheme.borderLight,
            width: selected ? 1.8 : 1.1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.brandDark),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.neutralGray,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: selected ? AppTheme.brandDark : AppTheme.neutralGray,
            ),
          ],
        ),
      ),
    );
  }
}
