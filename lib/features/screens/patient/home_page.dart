import 'package:flutter/material.dart';

import '../../../services/api_service.dart';
import 'recorder/recorder_panel.dart';

class PatientHomePage extends StatelessWidget {
  const PatientHomePage({
    super.key,
    this.loadQuestion,
    this.recorderBuilder,
  });

  final QuestionLoader? loadQuestion;
  final PatientRecorderBuilder? recorderBuilder;

  @override
  Widget build(BuildContext context) {
    return QuestionRecorderPage(
      loadQuestion: loadQuestion ?? ApiService.getDailyQuestion,
      recorderBuilder: recorderBuilder,
    );
  }
}
