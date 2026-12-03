import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../tracker/data/tracker_repository.dart';
import '../data/ai_assistant.dart';

class ChatMessage extends Equatable {
  const ChatMessage({
    required this.text,
    required this.fromUser,
    required this.time,
  });

  final String text;
  final bool fromUser;
  final DateTime time;

  @override
  List<Object?> get props => [text, fromUser, time];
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
    emit(
      AssistantState(
        messages: [
          ...state.messages,
          ChatMessage(text: q, fromUser: true, time: DateTime.now()),
        ],
        isTyping: true,
      ),
    );
    final answer = await _ai.reply(q, _tracker.current);
    if (isClosed) return;
    emit(
      AssistantState(
        messages: [
          ...state.messages,
          ChatMessage(text: answer, fromUser: false, time: DateTime.now()),
        ],
      ),
    );
  }
}
