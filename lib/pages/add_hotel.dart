import 'package:flutter/material.dart';

import '../hotels/hotel.dart';
import '../hotels/hotel_repository.dart';

class AddHotel extends StatefulWidget {
  const AddHotel({super.key, required this.repository});

  final HotelRepository repository;

  @override
  State<AddHotel> createState() => _AddHotelState();
}

class _AddHotelState extends State<AddHotel> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _location = TextEditingController();
  final _description = TextEditingController();
  final _rate = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _description.dispose();
    _rate.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.repository.addHotel(
        Hotel(
          name: _name.text.trim(),
          location: _location.text.trim(),
          description: _description.text.trim(),
          nightlyRate: int.parse(_rate.text.trim(), radix: 10),
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo guardar el hotel.')),
      );
    }
  }

  Widget _textField(
    TextEditingController controller,
    String label,
    int limit, {
    int lines = 1,
  }) {
    return TextFormField(
      controller: controller,
      enabled: !_saving,
      decoration: InputDecoration(labelText: label),
      maxLength: limit,
      maxLines: lines,
      validator: (value) =>
          (value ?? '').trim().isEmpty ? 'Completa este campo.' : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Agregar hotel')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _textField(_name, 'Nombre', 120),
            _textField(_location, 'Ubicación', 160),
            _textField(_description, 'Descripción', 2000, lines: 4),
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
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Guardando…' : 'Guardar hotel'),
            ),
          ],
        ),
      ),
    );
  }
}
