import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../hotels/hotel_repository.dart';
import '../services/travel_ai_service.dart';
import '../services/travel_chat_history.dart';
import '../theme/app_theme.dart';
import 'book_stay.dart';

const _aiSkyBlue = Color(0xFF72B8DC);
const _aiTeal = Color(0xFF2D859E);
const _aiSageGreen = Color(0xFF83BE63);
const _aiMint = Color(0xFFCDECC1);

// Pantalla del asistente de viajes con IA (Gemini): esfera animada, conversación nueva e historial por sesiones.
class TravelAIPage extends StatefulWidget {
  const TravelAIPage({super.key, required this.repository});

  final HotelRepository repository;

  @override
  State<TravelAIPage> createState() => _TravelAIPageState();
}

class _TravelAIPageState extends State<TravelAIPage> {
  late TravelAIService _assistant = TravelAIService(widget.repository);
  late final _history = TravelChatHistory();
  final _input = TextEditingController();
  final _messages = <({String text, bool user, BookingProposal? proposal})>[];
  final _scroll = ScrollController();
  final _turns = <TravelChatTurn>[];
  bool _sending = false;
  String? _historyNotice;
  ({String id, TravelChatTurn turn, BookingProposal? proposal})? _pendingSave;

  static const _suggestions = [
    'Hotel en Mérida hasta 2,500 MXN por noche',
    'Cabaña en Valle de Bravo para 2 personas',
  ];

  bool get _supportsAssistant =>
      kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.windows &&
          defaultTargetPlatform != TargetPlatform.linux);

  void _startNewConversation() {
    if (_sending) return;
    setState(() {
      _assistant = TravelAIService(widget.repository);
      _turns.clear();
      _messages.clear();
      _historyNotice = null;
      _pendingSave = null;
    });
  }

  Future<void> _openHistorySheet() async {
    if (!_supportsAssistant || _sending) return;
    final selected = await showModalBottomSheet<TravelChatSession>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _HistorySheet(history: _history),
    );
    if (!mounted || selected == null) return;
    setState(() {
      _assistant = TravelAIService(widget.repository);
      _turns
        ..clear()
        ..addAll(selected.turns);
      _messages.clear();
      for (final turn in selected.turns) {
        _messages.add((text: turn.question, user: true, proposal: null));
        _messages.add((text: turn.answer, user: false, proposal: null));
      }
      _historyNotice = null;
      _pendingSave = null;
    });
    _showLatest();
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
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send([String? preset]) async {
    final message = (preset ?? _input.text).trim();
    if (_sending || _pendingSave != null || message.isEmpty) {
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
  Widget build(BuildContext context) {
    final showWelcome = _messages.isEmpty;
    final busy = _sending || _pendingSave != null;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: !_supportsAssistant
                ? Column(
                    children: [
                      _TopBar(showTitle: true),
                      const Expanded(
                        child: Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Abre la versión web en Chrome para usar el asistente.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      _TopBar(
                        showTitle: !showWelcome,
                        thinking: _sending,
                        showNewChat: _messages.isNotEmpty,
                        onHistoryTap: _openHistorySheet,
                        onNewChatTap: _startNewConversation,
                      ),
                      Expanded(
                        child: showWelcome
                            ? _WelcomeView(
                                thinking: _sending,
                                suggestions: _suggestions,
                                onSuggestionTap: _send,
                              )
                            : ListView(
                                controller: _scroll,
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  8,
                                  16,
                                  16,
                                ),
                                children: [
                                  for (final message in _messages)
                                    _ChatBubble(
                                      text: message.text,
                                      isUser: message.user,
                                      proposal: message.proposal,
                                      onReview: _review,
                                    ),
                                  if (_sending) const _ThinkingBubble(),
                                ],
                              ),
                      ),
                      if (_historyNotice != null || _pendingSave != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              if (_historyNotice case final notice?)
                                Text(
                                  notice,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.neutralGray,
                                  ),
                                )
                              else
                                const SizedBox.shrink(),
                              if (_pendingSave != null && !_sending)
                                TextButton(
                                  onPressed: _retrySave,
                                  child: const Text('Reintentar guardado'),
                                ),
                            ],
                          ),
                        ),
                      _ComposerCard(
                        controller: _input,
                        busy: busy,
                        onSend: _send,
                      ),
                    ],
                  ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.showTitle,
    this.thinking = false,
    this.showNewChat = false,
    this.onHistoryTap,
    this.onNewChatTap,
  });

  final bool showTitle;
  final bool thinking;
  final bool showNewChat;
  final VoidCallback? onHistoryTap;
  final VoidCallback? onNewChatTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          _CircleBarButton(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Volver',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          if (showTitle) ...[
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: _aiSkyBlue.withValues(alpha: 0.24)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _LivingAiOrb(size: 22, thinking: thinking),
                  const SizedBox(width: 8),
                  const Text(
                    'Asistente de viajes',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.brandDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const Spacer(),
          if (showNewChat && onNewChatTap != null) ...[
            _CircleBarButton(
              icon: Icons.edit_square,
              iconSize: 19,
              tooltip: 'Nueva conversación',
              onTap: onNewChatTap!,
            ),
            const SizedBox(width: 8),
          ],
          if (onHistoryTap != null)
            _CircleBarButton(
              icon: Icons.history_rounded,
              iconSize: 21,
              tooltip: 'Conversaciones anteriores',
              onTap: onHistoryTap!,
            ),
        ],
      ),
    );
  }
}

class _CircleBarButton extends StatelessWidget {
  const _CircleBarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconSize = 24,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 1,
        shadowColor: Colors.black12,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: iconSize, color: AppTheme.brandDark),
          ),
        ),
      ),
    );
  }
}

class _HistorySheet extends StatefulWidget {
  const _HistorySheet({required this.history});

  final TravelChatHistory history;

  @override
  State<_HistorySheet> createState() => _HistorySheetState();
}

class _HistorySheetState extends State<_HistorySheet> {
  late final Future<List<TravelChatSession>> _future =
      widget.history.loadSessions();

  String _formatDate(BuildContext context, DateTime? dt) {
    if (dt == null) return 'Conversación guardada';
    final loc = MaterialLocalizations.of(context);
    final date = loc.formatCompactDate(dt);
    final time = loc.formatTimeOfDay(TimeOfDay.fromDateTime(dt));
    return '$date · $time';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderLight,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  _LivingAiOrb(size: 24),
                  SizedBox(width: 10),
                  Text(
                    'Conversaciones anteriores',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.brandDark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: FutureBuilder<List<TravelChatSession>>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 36),
                        child: Center(
                          child: _LivingAiOrb(size: 46, thinking: true),
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'No se pudieron cargar las conversaciones anteriores.',
                          style: TextStyle(color: AppTheme.neutralGray),
                        ),
                      );
                    }
                    final sessions =
                        snapshot.data ?? const <TravelChatSession>[];
                    if (sessions.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'Todavía no tienes conversaciones guardadas.',
                          style: TextStyle(color: AppTheme.neutralGray),
                        ),
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: sessions.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final session = sessions[index];
                        final count = session.turns.length;
                        return Material(
                          color: const Color(0xFFF6FAFC),
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.of(context).pop(session),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          session.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.brandDark,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${_formatDate(context, session.updatedAt)} · $count ${count == 1 ? 'mensaje' : 'mensajes'}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.neutralGray,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppTheme.neutralGray,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomeView extends StatelessWidget {
  const _WelcomeView({
    required this.thinking,
    required this.suggestions,
    required this.onSuggestionTap,
  });

  final bool thinking;
  final List<String> suggestions;
  final ValueChanged<String> onSuggestionTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Spacer(flex: 2),
        _LivingAiOrb(size: 112, thinking: thinking),
        const SizedBox(height: 26),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            'Hola, ¿qué estancia\nbuscas hoy?',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              height: 1.28,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.3,
              color: AppTheme.brandDark,
            ),
          ),
        ),
        const Spacer(flex: 3),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(
            children: [
              for (var i = 0; i < suggestions.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _SuggestionChip(
                    label: suggestions[i],
                    onTap: () => onSuggestionTap(suggestions[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(16),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _aiSkyBlue.withValues(alpha: 0.25),
            ),
            boxShadow: [
              BoxShadow(
                color: _aiTeal.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.3,
              color: AppTheme.charcoalSoft,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.text,
    required this.isUser,
    required this.proposal,
    required this.onReview,
  });

  final String text;
  final bool isUser;
  final BookingProposal? proposal;
  final ValueChanged<BookingProposal> onReview;

  @override
  Widget build(BuildContext context) {
    if (isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10, left: 48),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2D859E), Color(0xFF4CA57D)],
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomLeft: Radius.circular(20),
              bottomRight: Radius.circular(6),
            ),
            boxShadow: [
              BoxShadow(
                color: _aiTeal.withValues(alpha: 0.16),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: SelectableText(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14.5,
              height: 1.4,
            ),
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12, right: 36),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.94),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(20),
            bottomLeft: Radius.circular(20),
            bottomRight: Radius.circular(20),
          ),
          border: Border.all(color: _aiSkyBlue.withValues(alpha: 0.22)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: _LivingAiOrb(size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SelectableText(
                    text,
                    style: const TextStyle(
                      color: AppTheme.brandDark,
                      fontSize: 14.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
            if (proposal case final p?) ...[
              const SizedBox(height: 12),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: _aiMint.withValues(alpha: 0.65),
                  foregroundColor: const Color(0xFF1E5E4B),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => onReview(p),
                icon: const Icon(Icons.event_available_rounded, size: 18),
                label: Text('Revisar reserva · ${p.hotel.name}'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ThinkingBubble extends StatelessWidget {
  const _ThinkingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _aiSkyBlue.withValues(alpha: 0.25)),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _LivingAiOrb(size: 24, thinking: true),
            SizedBox(width: 10),
            Text(
              'Buscando opciones para ti...',
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.neutralGray,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComposerCard extends StatelessWidget {
  const _ComposerCard({
    required this.controller,
    required this.busy,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool busy;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _aiSkyBlue.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: _aiTeal.withValues(alpha: 0.10),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: controller,
            maxLength: TravelAIService.maxMessageLength,
            minLines: 1,
            maxLines: 3,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => onSend(),
            decoration: const InputDecoration(
              hintText: 'Escribe sobre tu viaje...',
              hintStyle: TextStyle(color: AppTheme.neutralGray, fontSize: 14.5),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 4),
              counterText: '',
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F8FA),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _aiSkyBlue.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _LivingAiOrb(size: 16, thinking: busy),
                    const SizedBox(width: 6),
                    const Text(
                      'Asistente IA',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.charcoalSoft,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: busy ? null : onSend,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: busy ? 0.45 : 1,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [_aiTeal, _aiSageGreen],
                      ),
                    ),
                    child: const Icon(
                      Icons.arrow_upward_rounded,
                      size: 19,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LivingAiOrb extends StatefulWidget {
  const _LivingAiOrb({required this.size, this.thinking = false});

  final double size;
  final bool thinking;

  @override
  State<_LivingAiOrb> createState() => _LivingAiOrbState();
}

class _LivingAiOrbState extends State<_LivingAiOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.thinking ? 2400 : 5400),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant _LivingAiOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.thinking != widget.thinking) {
      _controller.duration = Duration(
        milliseconds: widget.thinking ? 2400 : 5400,
      );
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final wave = math.sin(t * 2 * math.pi);
        final pulseAmp = widget.thinking ? 0.07 : 0.035;
        final floatOffset = widget.size >= 48 ? wave * 3.2 : 0.0;
        return Transform.translate(
          offset: Offset(0, floatOffset),
          child: Transform.scale(
            scale: 1 + wave * pulseAmp,
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: _LivingOrbPainter(progress: t, thinking: widget.thinking),
            ),
          ),
        );
      },
    );
  }
}

class _LivingOrbPainter extends CustomPainter {
  const _LivingOrbPainter({required this.progress, required this.thinking});

  final double progress;
  final bool thinking;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final angle = progress * 2 * math.pi;

    // Outer breathing halo
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          _aiSkyBlue.withValues(alpha: thinking ? 0.42 : 0.28),
          _aiSageGreen.withValues(alpha: thinking ? 0.26 : 0.16),
          Colors.transparent,
        ],
        stops: const [0.45, 0.78, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 1.38));
    canvas.drawCircle(center, radius * 1.38, glowPaint);

    // Clip interior fluid energy
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
    );

    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment(math.cos(angle), math.sin(angle)),
        end: Alignment(-math.cos(angle), -math.sin(angle)),
        colors: const [_aiSkyBlue, _aiTeal, _aiSageGreen],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, basePaint);

    // Orbiting internal plasma blobs for organic "alive" motion
    final blurSigma = math.max(2.0, radius * 0.28);
    void drawPlasmaBlob(double phase, double orbitScale, double blobScale, Color color) {
      final a = angle + phase;
      final blobCenter = center +
          Offset(
            math.cos(a) * radius * orbitScale,
            math.sin(a * 1.3) * radius * orbitScale,
          );
      final paint = Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurSigma);
      canvas.drawCircle(blobCenter, radius * blobScale, paint);
    }

    drawPlasmaBlob(0.0, 0.36, 0.56, _aiMint.withValues(alpha: 0.72));
    drawPlasmaBlob(2.1, 0.32, 0.52, const Color(0xFF4AD3C5).withValues(alpha: 0.58));
    drawPlasmaBlob(4.2, 0.28, 0.48, const Color(0xFF9DE070).withValues(alpha: 0.65));

    // Subtle specular energy arcs when orb is large enough
    if (radius >= 20) {
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(1.2, radius * 0.03)
        ..color = Colors.white.withValues(alpha: 0.42);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle * 0.6);
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: radius * 0.76),
        -0.4,
        1.5,
        false,
        arcPaint,
      );
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: radius * 0.62),
        2.1,
        1.2,
        false,
        arcPaint..color = Colors.white.withValues(alpha: 0.28),
      );
      canvas.restore();
    }

    // Soft top-left glass sheen
    final sheen = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.42, -0.45),
        radius: 0.75,
        colors: [
          Colors.white.withValues(alpha: 0.55),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, sheen);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LivingOrbPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.thinking != thinking;
}
