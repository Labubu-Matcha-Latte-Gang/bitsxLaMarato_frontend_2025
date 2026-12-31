import 'package:flutter/material.dart';

import '../../../services/api_service.dart';
import 'recorder/recorder_panel.dart';

class PatientDiaryPage extends StatelessWidget {
  const PatientDiaryPage({
    super.key,
    this.loadQuestion,
    this.recorderBuilder,
  });

  final QuestionLoader? loadQuestion;
  final PatientRecorderBuilder? recorderBuilder;

  @override
  Widget build(BuildContext context) {
    return QuestionRecorderPage(
      loadQuestion: loadQuestion ?? ApiService.getDiaryQuestion,
      recorderBuilder: recorderBuilder,
      diary: true,
    );
  }
}
