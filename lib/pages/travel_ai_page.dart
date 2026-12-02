import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../hotels/hotel_repository.dart';
import '../services/travel_ai_service.dart';
import '../services/travel_chat_history.dart';
import 'book_stay.dart';

class TravelAIPage extends StatefulWidget {
  const TravelAIPage({super.key, required this.repository});

  final HotelRepository repository;

  @override
  State<TravelAIPage> createState() => _TravelAIPageState();
}

class _TravelAIPageState extends State<TravelAIPage> {
  late final _assistant = TravelAIService(widget.repository);
  late final _history = TravelChatHistory();
  final _input = TextEditingController();
  final _messages = <({String text, bool user, BookingProposal? proposal})>[];
  final _scroll = ScrollController();
  final _turns = <TravelChatTurn>[];
  bool _sending = false;
  bool _loadingHistory = false;
  String? _historyNotice;
  ({String id, TravelChatTurn turn, BookingProposal? proposal})? _pendingSave;

  bool get _supportsAssistant =>
      kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.windows &&
          defaultTargetPlatform != TargetPlatform.linux);

  @override
  void initState() {
    super.initState();
    if (_supportsAssistant) {
      _loadingHistory = true;
      _loadHistory();
    }
  }

  Future<void> _loadHistory() async {
    try {
      final turns = await _history.load();
      if (!mounted) return;
      setState(() {
        _turns.addAll(turns);
        for (final turn in turns) {
          _messages.add((text: turn.question, user: true, proposal: null));
          _messages.add((text: turn.answer, user: false, proposal: null));
        }
      });
      _showLatest();
    } catch (_) {
      if (mounted) {
        setState(() => _historyNotice = 'No se pudo cargar tu historial.');
      }
    } finally {
      if (mounted) setState(() => _loadingHistory = false);
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _showLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _send() async {
    final message = _input.text.trim();
    if (_sending || _loadingHistory || _pendingSave != null || message.isEmpty) {
      return;
    }
    _input.clear();
    setState(() {
      _sending = true;
      _messages.add((text: message, user: true, proposal: null));
    });
    _showLatest();
    try {
      final reply = await _assistant.send(message, history: _turns);
      final turn = (question: message, answer: reply.text);
      _pendingSave = (
        id: _history.newTurnId(),
        turn: turn,
        proposal: reply.proposal,
      );
      await _saveReply();
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _messages.add((
          text: error is TravelAISetupException
              ? 'El asistente necesita que este dispositivo esté registrado en Firebase App Check.'
              : 'No se pudo conectar con el asistente. Intenta de nuevo.',
          user: false,
          proposal: null,
        )),
      );
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _showLatest();
      }
    }
  }

  Future<void> _saveReply() async {
    final pending = _pendingSave;
    if (pending == null) return;
    try {
      await _history.save(pending.id, pending.turn);
      _pendingSave = null;
      if (mounted) {
        setState(() {
          _turns.add(pending.turn);
          _historyNotice = 'Conversación guardada';
          _messages.add((
            text: pending.turn.answer,
            user: false,
            proposal: pending.proposal,
          ));
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _historyNotice = 'No se pudo guardar la respuesta.');
      }
    }
  }

  Future<void> _retrySave() async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await _saveReply();
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _showLatest();
      }
    }
  }

  Future<void> _review(BookingProposal proposal) async {
    final confirmed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BookStay(
          hotel: proposal.hotel,
          repository: widget.repository,
          initialRange: DateTimeRange(
            start: proposal.checkIn,
            end: proposal.checkOut,
          ),
          confirmationActionLabel: 'Volver al asistente',
        ),
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      for (var i = 0; i < _messages.length; i++) {
        final message = _messages[i];
        if (message.proposal == proposal) {
          _messages[i] = (
            text: message.text,
            user: message.user,
            proposal: null,
          );
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Asistente de viajes')),
    body: !_supportsAssistant
        ? const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Abre la versión web en Chrome para usar el asistente.',
              ),
            ),
          )
        : SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_messages.isEmpty && !_loadingHistory)
                        const Text(
                          'Prueba: Busco un hotel en Mérida de hasta 2500 MXN por noche.',
                        ),
                      for (final message in _messages)
                        Card(
                          color: message.user
                              ? Theme.of(context).colorScheme.primaryContainer
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SelectableText(message.text),
                                if (message.proposal case final proposal?)
                                  OutlinedButton(
                                    onPressed: () => _review(proposal),
                                    child: Text(
                                      'Revisar reserva · ${proposal.hotel.name}',
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (_sending || _loadingHistory)
                        const LinearProgressIndicator(),
                    ],
                  ),
                ),
                if (_historyNotice case final notice?) Text(notice),
                if (_pendingSave != null && !_sending)
                  TextButton(
                    onPressed: _retrySave,
                    child: const Text('Reintentar guardado'),
                  ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          maxLength: 1000,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: const InputDecoration(
                            labelText: 'Escribe sobre tu viaje',
                            counterText: '',
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Enviar',
                        onPressed:
                            _sending || _loadingHistory || _pendingSave != null
                            ? null
                            : _send,
                        icon: const Icon(Icons.send),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
  );
}
