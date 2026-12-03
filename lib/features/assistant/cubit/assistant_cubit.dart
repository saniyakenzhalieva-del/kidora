import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_client.dart';
import '../../tracker/data/tracker_repository.dart';
import '../data/ai_assistant.dart';

class ChatMessage extends Equatable {
  const ChatMessage({
    required this.text,
    required this.fromUser,
    required this.time,
    this.isError = false,
  });

  final String text;
  final bool fromUser;
  final DateTime time;

  /// Сообщение об ошибке: показываем, но не отправляем в историю диалога.
  final bool isError;

  @override
  List<Object?> get props => [text, fromUser, time, isError];
}

class AssistantState extends Equatable {
  const AssistantState({this.messages = const [], this.isTyping = false});

  final List<ChatMessage> messages;
  final bool isTyping;

  @override
  List<Object?> get props => [messages, isTyping];
}

class AssistantCubit extends Cubit<AssistantState> {
  AssistantCubit(this._ai, this._tracker)
    : super(
        AssistantState(
          messages: [
            ChatMessage(
              text:
                  'Здравствуйте! Я AI-помощник Kidora. Я анализирую данные кулона '
                  '${_tracker.current.child.name} и отвечаю на вопросы о местоположении, '
                  'маршруте и самочувствии.',
              fromUser: false,
              time: DateTime.now(),
            ),
          ],
        ),
      );

  final AiAssistant _ai;
  final TrackerRepository _tracker;

  static const suggestions = [
    'Где она сейчас?',
    'Как температура?',
    'Куда ходила сегодня?',
    'Сводка за день',
    'Всё в порядке?',
  ];

  Future<void> send(String text) async {
    final q = text.trim();
    if (q.isEmpty || state.isTyping) return;
    // Приветствие (первое сообщение) и ошибки в контекст не идут.
    final history = [
      for (final m in state.messages.skip(1))
        if (!m.isError) (fromUser: m.fromUser, text: m.text),
    ];
    emit(
      AssistantState(
        messages: [
          ...state.messages,
          ChatMessage(text: q, fromUser: true, time: DateTime.now()),
        ],
        isTyping: true,
      ),
    );
    ChatMessage answer;
    try {
      final text = await _ai.reply(q, _tracker.current, history: history);
      answer = ChatMessage(text: text, fromUser: false, time: DateTime.now());
    } on ApiException catch (e) {
      answer = ChatMessage(
        text: e.message,
        fromUser: false,
        time: DateTime.now(),
        isError: true,
      );
    } catch (_) {
      answer = ChatMessage(
        text: 'Не получилось получить ответ. Попробуйте ещё раз.',
        fromUser: false,
        time: DateTime.now(),
        isError: true,
      );
    }
    if (isClosed) return;
    emit(AssistantState(messages: [...state.messages, answer]));
  }
}
