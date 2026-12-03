import 'package:flutter/material.dart';

import '../hotels/hotel.dart';
import '../hotels/hotel_repository.dart';
import '../theme/app_theme.dart';
import '../wallet/wallet_models.dart';

// Pantalla heredada de Billetera (ya no se muestra en la barra principal tras migrar los pagos a Stripe).
class WalletPage extends StatefulWidget {
  const WalletPage({
    super.key,
    required this.repository,
    required this.walletStream,
    this.isHostMode = false,
  });

  final HotelRepository repository;
  final Stream<WalletState> walletStream;
  final bool isHostMode;

  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  final _couponCtrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _couponCtrl.dispose();
    super.dispose();
  }

  Future<void> _quickTopUp(int amount, List<SavedCard> cards) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.repository.topUpWallet(
        amount,
        card: cards.isNotEmpty ? cards.first : null,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Se abonaron +$amount MXN a tu billetera.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openCustomTopUpSheet(List<SavedCard> cards) async {
    final amountCtrl = TextEditingController(text: '1000');
    SavedCard? selectedCard = cards.isNotEmpty ? cards.first : null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 22,
                right: 22,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Recargar saldo',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Monto a recargar (MXN)',
                      prefixIcon: Icon(Icons.attach_money_rounded),
                    ),
                  ),
                  if (cards.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Cargar desde tarjeta',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    for (final c in cards)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          selectedCard?.id == c.id
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: AppTheme.brandDark,
                        ),
                        title: Text(
                          '${c.brand} •••• ${c.last4}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text('Vence ${c.expiry}'),
                        onTap: () => setModalState(() => selectedCard = c),
                      ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () async {
                      final parsed = int.tryParse(amountCtrl.text.trim());
                      if (parsed == null || parsed < 50 || parsed > 100000) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Ingresa un monto entre 50 y 100,000 MXN.',
                            ),
                          ),
                        );
                        return;
                      }
                      Navigator.of(ctx).pop();
                      await _quickTopUp(parsed, selectedCard != null ? [selectedCard!] : const []);
                    },
                    child: const Text('Confirmar recarga'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openAddCardSheet() async {
    final formKey = GlobalKey<FormState>();
    final numberCtrl = TextEditingController();
    final holderCtrl = TextEditingController();
    final expiryCtrl = TextEditingController();
    final cvvCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 22,
            right: 22,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Agregar tarjeta',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: numberCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Número de tarjeta (16 dígitos)',
                    hintText: '4242 4242 4242 4242',
                    prefixIcon: Icon(Icons.credit_card_rounded),
                  ),
                  validator: (v) {
                    final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                    if (digits.length < 15 || digits.length > 16) {
                      return 'Escribe los 15 o 16 dígitos de tu tarjeta.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: holderCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nombre del titular',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? 'Escribe el nombre del titular.'
                      : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: expiryCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Vencimiento (MM/AA)',
                          hintText: '08/29',
                        ),
                        validator: (v) =>
                            !RegExp(r'^\d{2}/\d{2}$').hasMatch((v ?? '').trim())
                            ? 'Formato MM/AA'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: cvvCtrl,
                        keyboardType: TextInputType.number,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'CVV',
                          hintText: '123',
                        ),
                        validator: (v) =>
                            (v ?? '').trim().length < 3 ? '3 o 4 dígitos' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    final digits = numberCtrl.text.replaceAll(
                      RegExp(r'\D'),
                      '',
                    );
                    final card = SavedCard(
                      id: 'card-${DateTime.now().millisecondsSinceEpoch}',
                      brand: SavedCard.detectBrand(digits),
                      last4: digits.substring(digits.length - 4),
                      holderName: holderCtrl.text.trim(),
                      expiry: expiryCtrl.text.trim(),
                    );
                    Navigator.of(ctx).pop();
                    await widget.repository.addSavedCard(card);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Tarjeta ${card.brand} •••• ${card.last4} guardada.',
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text('Guardar tarjeta'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _redeem(String rawCode) async {
    final code = rawCode.trim();
    if (code.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final bonus = await widget.repository.redeemCoupon(code);
      _couponCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('¡Cupón aplicado! Se abonaron +$bonus MXN.'),
          ),
        );
      }
    } on WalletException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openWithdrawSheet(int availableAmount) async {
    final clabeCtrl = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 22,
            right: 22,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Retirar ganancias a banco',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'Disponible para transferir: $availableAmount MXN',
                style: const TextStyle(color: AppTheme.neutralGray),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: clabeCtrl,
                keyboardType: TextInputType.number,
                maxLength: 18,
                decoration: const InputDecoration(
                  labelText: 'CLABE interbancaria (18 dígitos)',
                  prefixIcon: Icon(Icons.account_balance_outlined),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  final digits = clabeCtrl.text.replaceAll(RegExp(r'\D'), '');
                  if (digits.length != 18) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text('Ingresa los 18 dígitos de tu CLABE.'),
                      ),
                    );
                    return;
                  }
                  Navigator.of(ctx).pop();
                  await widget.repository.withdrawHostEarnings(
                    availableAmount,
                    digits,
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Retiro por $availableAmount MXN enviado a tu cuenta.',
                        ),
                      ),
                    );
                  }
                },
                child: Text('Retirar $availableAmount MXN'),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context).formatCompactDate;

    return SafeArea(
      child: StreamBuilder<WalletState>(
        stream: widget.walletStream,
        builder: (context, snapshot) {
          final wallet = snapshot.data ?? const WalletState();

          if (widget.isHostMode) {
            return _HostEarningsBody(
              repository: widget.repository,
              wallet: wallet,
              onWithdraw: _openWithdrawSheet,
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: [
              Text(
                'Billetera',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Administra tu saldo de viaje, tarjetas guardadas y cupones.',
                style: TextStyle(color: AppTheme.neutralGray),
              ),
              const SizedBox(height: 18),

              // 1. Tarjeta principal de Saldo
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppTheme.brandWine, AppTheme.brandDark],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Saldo de prueba disponible',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.account_balance_wallet_rounded,
                                size: 15,
                                color: Colors.white,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Estancias Pay',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '\$${wallet.balance} MXN',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Recarga rápida',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final preset in const [200, 500, 1000])
                          ActionChip(
                            color: WidgetStateProperty.resolveWith(
                              (states) => states.contains(WidgetState.disabled)
                                  ? AppTheme.inputSoft
                                  : AppTheme.brandBlue,
                            ),
                            side: BorderSide.none,
                            label: Text(
                              '+\$$preset',
                              style: const TextStyle(
                                color: AppTheme.brandDark,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: _busy
                                ? null
                                : () => _quickTopUp(preset, wallet.cards),
                          ),
                        ActionChip(
                          color: WidgetStateProperty.resolveWith(
                            (states) => states.contains(WidgetState.disabled)
                                ? AppTheme.inputSoft
                                : AppTheme.brandRose,
                          ),
                          side: BorderSide.none,
                          label: const Text(
                            'Otro monto',
                            style: TextStyle(
                              color: AppTheme.brandWine,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: _busy
                              ? null
                              : () => _openCustomTopUpSheet(wallet.cards),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 26),

              // 2. Tarjetas guardadas (Visa / Mastercard)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Métodos de pago',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  TextButton.icon(
                    onPressed: _openAddCardSheet,
                    icon: const Icon(Icons.add_card_rounded, size: 18),
                    label: const Text('Agregar tarjeta'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (wallet.cards.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.credit_card_outlined,
                        color: AppTheme.neutralGray,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Agrega una tarjeta Visa o Mastercard para recargar saldo o pagar tus reservas directo.',
                          style: TextStyle(
                            color: AppTheme.neutralGray,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                SizedBox(
                  height: 158,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: wallet.cards.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, index) {
                      final card = wallet.cards[index];
                      final isMaster = card.brand == 'Mastercard';
                      return Container(
                        width: 260,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: LinearGradient(
                            colors: isMaster
                                ? const [AppTheme.brandWine, AppTheme.charcoalSoft]
                                : const [AppTheme.brandDark, AppTheme.charcoalSoft],
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  card.brand.toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () =>
                                      widget.repository.removeSavedCard(
                                        card.id,
                                      ),
                                  child: const Icon(
                                    Icons.delete_outline,
                                    color: Colors.white70,
                                    size: 19,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '••••  ••••  ••••  ${card.last4}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.4,
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    card.holderName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                Text(
                                  card.expiry,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),

              const SizedBox(height: 26),

              // 3. Cupones promocionales estilo Airbnb
              const Text(
                'Cupones y créditos de regalo',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _couponCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        hintText: 'Código (ej. VIAJE500)',
                        prefixIcon: Icon(Icons.confirmation_number_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: _busy
                        ? null
                        : () => _redeem(_couponCtrl.text),
                    child: const Text('Canjear'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in AvailableCoupons.catalog.entries)
                    if (!wallet.redeemedCoupons.contains(entry.key))
                      InkWell(
                        onTap: _busy ? null : () => _redeem(entry.key),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.brandWine.withValues(alpha: 0.09),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppTheme.brandWine.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Text(
                            '${entry.key} (+\$${entry.value.$1})',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.brandWine,
                            ),
                          ),
                        ),
                      ),
                ],
              ),

              const SizedBox(height: 28),

              // 4. Historial de movimientos
              const Text(
                'Movimientos recientes',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              if (wallet.transactions.isEmpty)
                const Text(
                  'Aún no tienes movimientos registrados en tu billetera.',
                  style: TextStyle(color: AppTheme.neutralGray),
                )
              else
                for (final tx in wallet.transactions) ...[
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: tx.isPositive
                            ? Colors.green.shade50
                            : Colors.red.shade50,
                        child: Icon(
                          tx.isPositive
                              ? Icons.south_west_rounded
                              : Icons.north_east_rounded,
                          color: tx.isPositive
                              ? Colors.green.shade700
                              : AppTheme.brandWine,
                          size: 19,
                        ),
                      ),
                      title: Text(
                        tx.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                      subtitle: Text(format(tx.createdAt)),
                      trailing: Text(
                        '${tx.isPositive ? '+' : ''}${tx.amount} MXN',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: tx.isPositive
                              ? Colors.green.shade700
                              : AppTheme.brandDark,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _HostEarningsBody extends StatelessWidget {
  const _HostEarningsBody({
    required this.repository,
    required this.wallet,
    required this.onWithdraw,
  });

  final HotelRepository repository;
  final WalletState wallet;
  final Future<void> Function(int availableAmount) onWithdraw;

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context).formatCompactDate;

    return StreamBuilder<List<Hotel>>(
      stream: repository.watchOwnedHotels(),
      builder: (context, hotelsSnap) {
        final hotels = hotelsSnap.data ?? const <Hotel>[];
        return FutureBuilder<List<List<HotelBooking>>>(
          future: Future.wait([
            for (final h in hotels)
              if (h.id != null) repository.watchHotelBookings(h).first,
          ]),
          builder: (context, bookingsSnap) {
            var grossEarnings = 0;
            var activeBookingsCount = 0;
            for (final list in bookingsSnap.data ?? const <List<HotelBooking>>[]) {
              for (final b in list) {
                if (!b.isCancelled) {
                  grossEarnings += b.total;
                  activeBookingsCount++;
                }
              }
            }
            final available = (grossEarnings - wallet.withdrawnTotal).clamp(
              0,
              999999999,
            );

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
              children: [
                Text(
                  'Ingresos y cobros',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Balance generado por las reservas en tus hoteles y casas.',
                  style: TextStyle(color: AppTheme.neutralGray),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      colors: [AppTheme.brandWine, AppTheme.charcoalSoft],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Disponible para retiro',
                        style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '\$$available MXN',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Acumulado histórico: \$$grossEarnings MXN · $activeBookingsCount reservas activas',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppTheme.brandWine,
                        ),
                        onPressed: available > 0
                            ? () => onWithdraw(available)
                            : null,
                        icon: const Icon(Icons.account_balance_rounded),
                        label: const Text('Retirar a cuenta CLABE'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                const Text(
                  'Historial de retiros y movimientos',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                if (wallet.transactions.isEmpty)
                  const Text(
                    'Aún no has realizado retiros bancarios.',
                    style: TextStyle(color: AppTheme.neutralGray),
                  )
                else
                  for (final tx in wallet.transactions) ...[
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.swap_horiz_rounded),
                        title: Text(
                          tx.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(format(tx.createdAt)),
                        trailing: Text(
                          '${tx.isPositive ? '+' : ''}${tx.amount} MXN',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            );
          },
        );
      },
    );
  }
}
