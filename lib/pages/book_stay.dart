import 'package:flutter/material.dart';

import '../hotels/hotel.dart';
import '../hotels/hotel_repository.dart';

class BookStay extends StatefulWidget {
  const BookStay({super.key, required this.hotel, required this.repository});

  final Hotel hotel;
  final HotelRepository repository;

  @override
  State<BookStay> createState() => _BookStayState();
}

class _BookStayState extends State<BookStay> {
  DateTimeRange? _range;
  StayDates? _dates;
  String? _notice;
  String? _confirmation;
  bool _saving = false;

  Future<void> _chooseDates() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateUtils.dateOnly(now),
      lastDate: DateTime(now.year, now.month, now.day + 365),
      initialDateRange: _range?.start.isBefore(DateUtils.dateOnly(now)) == true
          ? null
          : _range,
      helpText: 'Selecciona las fechas de tu estancia',
      saveText: 'Elegir fechas',
      confirmText: 'Elegir fechas',
    );
    if (!mounted || range == null) return;

    setState(() {
      _range = range;
      try {
        _dates = StayDates(range.start, range.end);
        _notice = null;
      } on ArgumentError {
        _dates = null;
        _notice = 'Elige entre 1 y ${StayDates.maxNights} noches.';
      }
    });
  }

  Future<void> _book() async {
    final dates = _dates;
    if (dates == null || _saving || _confirmation != null) return;
    if (_range!.start.isBefore(DateUtils.dateOnly(DateTime.now()))) {
      setState(() {
        _dates = null;
        _notice = 'La fecha de llegada ya pasó. Elige nuevas fechas.';
      });
      return;
    }

    setState(() {
      _saving = true;
      _notice = null;
    });
    try {
      final reference = await widget.repository.bookStay(widget.hotel, dates);
      if (mounted) setState(() => _confirmation = reference);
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
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Reservar estancia')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              widget.hotel.name,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            if (range != null) ...[
              Text('Llegada: ${format(range.start)}'),
              Text('Salida: ${format(range.end)}'),
              const SizedBox(height: 12),
            ],
            if (dates != null)
              Text(
                '${dates.nightCount} noches · ${dates.nightCount * widget.hotel.nightlyRate} MXN',
              ),
            const SizedBox(height: 16),
            if (_notice != null) Text(_notice!),
            if (_confirmation case final reference?) ...[
              const Text('Reserva confirmada'),
              Text('Folio: $reference'),
            ] else ...[
              OutlinedButton(
                onPressed: _saving ? null : _chooseDates,
                child: const Text('Elegir fechas'),
              ),
              FilledButton(
                onPressed: _saving || dates == null ? null : _book,
                child: Text(_saving ? 'Confirmando…' : 'Confirmar reserva'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
