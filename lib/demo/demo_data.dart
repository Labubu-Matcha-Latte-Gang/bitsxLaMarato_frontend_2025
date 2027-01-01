// Constant tables for the in-memory demo (Plan Appendix C / Spec 5).

class DemoPatientSpec {
  const DemoPatientSpec({
    required this.id,
    required this.name,
    required this.surname,
    required this.email,
    required this.age,
    required this.gender,
    required this.weightKg,
    required this.heightCm,
    required this.ailments,
    required this.treatments,
    required this.active14,
    required this.weeklyGlobal,
    required this.lastDaysAgo,
    required this.lastHour,
    required this.lastMinute,
    required this.firstWindowDays,
    required this.dailyAnswer,
    required this.diaryAnswer,
    required this.diaryDaysAgo,
    required this.windowsEndOffset,
    this.initialAssigned = true,
  });

  final String id;
  final String name;
  final String surname;
  final String email;
  final int age;
  final String gender;
  final double weightKg;
  final double heightCm;
  final String ailments;
  final String treatments;
  final String active14;
  final List<int> weeklyGlobal;
  final int lastDaysAgo;
  final int lastHour;
  final int lastMinute;
  final List<int> firstWindowDays;
  final String dailyAnswer;
  final String diaryAnswer;
  final int diaryDaysAgo;
  final int windowsEndOffset;
  final bool initialAssigned;
}

class DemoData {
  DemoData._();

  static const doctorProfile = <String, dynamic>{
    'email': 'doctor@exemple.test',
    'name': 'Demo',
    'surname': 'Doctor',
    'user_type': 'doctor',
    'role': {
      'gender': 'other',
      'patients': [
        'demo@exemple.test',
        'maria@exemple.test',
        'joan@exemple.test',
        'pere@exemple.test',
      ],
    },
  };

  static const demoPatientEmail = 'demo@exemple.test';
  static const demoDoctorEmail = 'doctor@exemple.test';

  static const defaultDailyAnswer =
      'Avui em sento bé, he dormit bastant bé i tinc ganes de fer activitats.';
  static const defaultDiaryAnswer =
      'Vaig cuinar amb la ràdio posada. Em va costar seguir la recepta, però va sortir bé.';

  static const patients = <DemoPatientSpec>[
    DemoPatientSpec(
      id: 'demo',
      name: 'Demo',
      surname: 'Pacient',
      email: 'demo@exemple.test',
      age: 45,
      gender: 'female',
      weightKg: 62.0,
      heightCm: 165.0,
      ailments: 'Deteriorament cognitiu lleu',
      treatments: 'Rehabilitació cognitiva',
      active14: '11011111101111',
      weeklyGlobal: [95, 94, 95, 93, 91, 89, 87, 85],
      lastDaysAgo: 0,
      lastHour: 8,
      lastMinute: 0,
      firstWindowDays: [0, 1, 2],
      dailyAnswer: defaultDailyAnswer,
      diaryAnswer: defaultDiaryAnswer,
      diaryDaysAgo: 1,
      windowsEndOffset: 0,
    ),
    DemoPatientSpec(
      id: 'maria',
      name: 'Maria',
      surname: 'Exemple',
      email: 'maria@exemple.test',
      age: 68,
      gender: 'female',
      weightKg: 55.0,
      heightCm: 158.0,
      ailments: 'Alzheimer en fase inicial',
      treatments: 'Donepezil i estimulació cognitiva',
      active14: '10101011111110',
      weeklyGlobal: [61, 63, 62, 66, 68, 70, 71, 74],
      lastDaysAgo: 1,
      lastHour: 18,
      lastMinute: 20,
      firstWindowDays: [1, 2, 4],
      dailyAnswer: 'Avui he sortit a caminar i després he fet el Memory.',
      diaryAnswer: 'Hem berenat a casa i he recordat els noms de tothom.',
      diaryDaysAgo: 2,
      windowsEndOffset: 0,
    ),
    DemoPatientSpec(
      id: 'joan',
      name: 'Joan',
      surname: 'Mostra',
      email: 'joan@exemple.test',
      age: 72,
      gender: 'male',
      weightKg: 80.0,
      heightCm: 175.0,
      ailments: 'Dèficit cognitiu postictus',
      treatments: 'Logopèdia i teràpia ocupacional',
      active14: '10100110111010',
      weeklyGlobal: [70, 69, 71, 70, 72, 70, 71, 71],
      lastDaysAgo: 1,
      lastHour: 11,
      lastMinute: 5,
      firstWindowDays: [1, 3, 4],
      dailyAnswer: 'Un dia tranquil. He llegit el diari al matí.',
      diaryAnswer: 'He fet el Sudoku amb calma i m’ha agradat.',
      diaryDaysAgo: 3,
      windowsEndOffset: 0,
    ),
    DemoPatientSpec(
      id: 'pere',
      name: 'Pere',
      surname: 'Fictici',
      email: 'pere@exemple.test',
      age: 55,
      gender: 'male',
      weightKg: 85.0,
      heightCm: 180.0,
      ailments: 'Deteriorament cognitiu lleu',
      treatments: '',
      active14: '11000000000000',
      weeklyGlobal: [82, 83, 81, 82, 83, 82],
      lastDaysAgo: 12,
      lastHour: 17,
      lastMinute: 40,
      firstWindowDays: [12, 13, 12],
      dailyAnswer: 'Avui he fet dues activitats i estic una mica cansat.',
      diaryAnswer: 'He escoltat música i m’he relaxat.',
      diaryDaysAgo: 13,
      windowsEndOffset: 1,
    ),
    DemoPatientSpec(
      id: 'anna',
      name: 'Anna',
      surname: 'Prova',
      email: 'anna@exemple.test',
      age: 34,
      gender: 'female',
      weightKg: 58.0,
      heightCm: 162.0,
      ailments: 'Dèficit d’atenció',
      treatments: '',
      active14: '',
      weeklyGlobal: [],
      lastDaysAgo: 0,
      lastHour: 0,
      lastMinute: 0,
      firstWindowDays: [],
      dailyAnswer: '',
      diaryAnswer: '',
      diaryDaysAgo: 0,
      windowsEndOffset: 0,
      initialAssigned: false,
    ),
  ];

  // Demo Pacient area series (D944).
  static const demoMemorySeries = [93, 92, 94, 92, 90, 88, 86, 85];
  static const demoWordsSeries = [97, 96, 96, 95, 95, 94, 93, 92];
  static const demoConcentrationSeries = [95, 94, 95, 92, 88, 85, 82, 78];

  // Demo Pacient speed series in seconds (D946).
  static const demoMemorySeconds = [104, 101, 106, 108, 111, 115, 118, 120];
  static const demoWordsSeconds = [196, 190, 192, 188, 185, 186, 182, 180];
  static const demoConcentrationSeconds = [
    118,
    120,
    119,
    124,
    127,
    129,
    133,
    135,
  ];

  // Demo Pacient speech metric series under backend keys (D947-949).
  static const speechMetricSeries = <String, List<num>>{
    'topic_adherence': [0.9, 0.91, 0.9, 0.89, 0.9, 0.88, 0.89, 0.88],
    'global_coherence': [0.88, 0.87, 0.89, 0.86, 0.87, 0.85, 0.86, 0.85],
    'semantic_drift': [0.8, 0.81, 0.8, 0.79, 0.81, 0.8, 0.78, 0.79],
    'idea_density': [0.5, 0.51, 0.49, 0.5, 0.48, 0.47, 0.47, 0.46],
    'avg_sentence_length': [12.4, 12.1, 12.6, 11.9, 11.8, 11.5, 11.4, 11.2],
    'sentence_count': [6, 5, 6, 5, 5, 5, 4, 4],
    'noun_count': [14, 13, 14, 12, 12, 11, 10, 9],
    'pronoun_count': [4, 4, 5, 4, 4, 5, 5, 5],
    'pronoun_noun_ratio': [0.29, 0.31, 0.36, 0.33, 0.33, 0.45, 0.5, 0.56],
  };

  static const answerMetrics = <String, double>{
    'sentiment': 0.70,
    'coherence': 0.85,
    'vocabulary_richness': 0.60,
  };

  static const dailyQuestion = <String, dynamic>{
    'id': 'q-daily-demo',
    'text': 'Com et sents avui? Explica’ns com ha anat el teu dia.',
    'question_type': 'daily',
    'difficulty': 1.0,
  };

  static const diaryQuestion = <String, dynamic>{
    'id': 'q-diary-demo',
    'text': 'Quines activitats has fet avui que t’han fet sentir bé?',
    'question_type': 'diary',
    'difficulty': 1.0,
  };

  static const activities = <Map<String, dynamic>>[
    {
      'id': 'act-001',
      'title': 'Memory Animals',
      'description': 'Troba les parelles d’animals girant les cartes.',
      'activity_type': 'multitasking',
      'difficulty': 2.0,
    },
    {
      'id': 'act-002',
      'title': 'Memory Monuments',
      'description': 'Troba les parelles de monuments històrics.',
      'activity_type': 'multitasking',
      'difficulty': 3.0,
    },
    {
      'id': 'act-003',
      'title': 'Wordle Fàcil',
      'description': 'Endevina la paraula de 5 lletres en 6 intents.',
      'activity_type': 'words',
      'difficulty': 1.0,
    },
    {
      'id': 'act-004',
      'title': 'Wordle (mitjà)',
      'description': 'Endevina la paraula de 5 lletres en 6 intents.',
      'activity_type': 'words',
      'difficulty': 3.0,
    },
    {
      'id': 'act-005',
      'title': 'Wordle (difícil)',
      'description': 'Endevina la paraula de 5 lletres en 6 intents.',
      'activity_type': 'words',
      'difficulty': 5.0,
    },
    {
      'id': 'ed1f215e-69e8-48cb-bcf8-6eed7e1052e0',
      'title': 'Sorting',
      'description': 'Ordena les cartes seguint patrons lògics.',
      'activity_type': 'sorting',
      'difficulty': 2.0,
    },
    {
      'id': '963361f5-7ea8-45e4-ace7-b9d6bb567998',
      'title': 'WCST: Pràctica Estàndard',
      'description':
          'Dedueix la regla amb els encerts i els errors. 24 cartes.',
      'activity_type': 'sorting',
      'difficulty': 3.0,
    },
    {
      'id': '1083340c-2a65-4a35-b292-c0f92829006d',
      'title': 'WCST: Desafiament de Flexibilitat',
      'description': 'La regla canvia sovint i tens 2 minuts. 28 cartes.',
      'activity_type': 'sorting',
      'difficulty': 4.8,
    },
    {
      'id': 'act-008',
      'title': 'Sudoku (fàcil)',
      'description': 'Resol el trencaclosques numèric 9x9.',
      'activity_type': 'sorting',
      'difficulty': 1.0,
    },
    {
      'id': 'act-009',
      'title': 'Sudoku (mitjà)',
      'description': 'Resol el trencaclosques numèric 9x9.',
      'activity_type': 'sorting',
      'difficulty': 3.0,
    },
    {
      'id': 'act-010',
      'title': 'Sudoku (difícil)',
      'description': 'Resol el trencaclosques numèric 9x9.',
      'activity_type': 'sorting',
      'difficulty': 5.0,
    },
    {
      'id': 'dacad4aa-fedd-420a-b381-b1f78877f22e',
      'title': 'Stroop Test',
      'description':
          'Test d’interferència de colors per avaluar la concentració.',
      'activity_type': 'concentration',
      'difficulty': 3.0,
    },
  ];

  static const recommendedActivity = <String, dynamic>{
    'id': 'act-001',
    'title': 'Memory Animals',
    'description':
        'Troba les parelles d’animals girant les cartes. Ideal per exercitar la memòria visual.',
    'activity_type': 'multitasking',
    'difficulty': 2.0,
  };

  static const flashcardRecommendation = <String, dynamic>{
    'description':
        'El perfil cognitiu mostra fortaleses en velocitat de processament i memòria visual.',
    'recommendation':
        'Et recomanem fer activitats de concentració i multitasca per equilibrar el teu perfil. Prova el Stroop Test o els jocs de Sorting.',
    'reason':
        'Les activitats de concentració ajuden a millorar l’atenció selectiva i la capacitat de filtrar distraccions, àrees on hi ha marge de millora.',
    'areas': [
      {'area': 'Memòria', 'percentage': 78.0},
      {'area': 'Concentració', 'percentage': 65.0},
      {'area': 'Velocitat', 'percentage': 82.0},
      {'area': 'Multitasca', 'percentage': 55.0},
    ],
  };

  static const sampleTranscript =
      'Avui em sento força bé. He dormit bé i tinc energia per fer les activitats cognitives.';

  // Sample 33x33 QR path from D665.
  static const qrPath =
      'M0 0h1v1h-1zM1 0h1v1h-1zM2 0h1v1h-1zM3 0h1v1h-1zM4 0h1v1h-1zM5 0h1v1h-1zM6 0h1v1h-1zM8 0h1v1h-1zM9 0h1v1h-1zM11 0h1v1h-1zM13 0h1v1h-1zM14 0h1v1h-1zM15 0h1v1h-1zM16 0h1v1h-1zM26 0h1v1h-1zM27 0h1v1h-1zM28 0h1v1h-1zM29 0h1v1h-1zM30 0h1v1h-1zM31 0h1v1h-1zM32 0h1v1h-1z'
      'M0 1h1v1h-1zM6 1h1v1h-1zM9 1h1v1h-1zM10 1h1v1h-1zM12 1h1v1h-1zM13 1h1v1h-1zM14 1h1v1h-1zM16 1h1v1h-1zM17 1h1v1h-1zM18 1h1v1h-1zM19 1h1v1h-1zM22 1h1v1h-1zM26 1h1v1h-1zM32 1h1v1h-1z'
      'M0 2h1v1h-1zM2 2h1v1h-1zM3 2h1v1h-1zM4 2h1v1h-1zM6 2h1v1h-1zM9 2h1v1h-1zM11 2h1v1h-1zM12 2h1v1h-1zM14 2h1v1h-1zM15 2h1v1h-1zM17 2h1v1h-1zM18 2h1v1h-1zM19 2h1v1h-1zM20 2h1v1h-1zM21 2h1v1h-1zM22 2h1v1h-1zM23 2h1v1h-1zM24 2h1v1h-1zM26 2h1v1h-1zM28 2h1v1h-1zM29 2h1v1h-1zM30 2h1v1h-1zM32 2h1v1h-1z'
      'M0 3h1v1h-1zM2 3h1v1h-1zM3 3h1v1h-1zM4 3h1v1h-1zM6 3h1v1h-1zM8 3h1v1h-1zM12 3h1v1h-1zM16 3h1v1h-1zM17 3h1v1h-1zM19 3h1v1h-1zM20 3h1v1h-1zM23 3h1v1h-1zM26 3h1v1h-1zM28 3h1v1h-1zM29 3h1v1h-1zM30 3h1v1h-1zM32 3h1v1h-1z'
      'M0 4h1v1h-1zM2 4h1v1h-1zM3 4h1v1h-1zM4 4h1v1h-1zM6 4h1v1h-1zM8 4h1v1h-1zM9 4h1v1h-1zM10 4h1v1h-1zM11 4h1v1h-1zM12 4h1v1h-1zM16 4h1v1h-1zM18 4h1v1h-1zM21 4h1v1h-1zM23 4h1v1h-1zM26 4h1v1h-1zM28 4h1v1h-1zM29 4h1v1h-1zM30 4h1v1h-1zM32 4h1v1h-1z'
      'M0 5h1v1h-1zM6 5h1v1h-1zM8 5h1v1h-1zM10 5h1v1h-1zM11 5h1v1h-1zM15 5h1v1h-1zM17 5h1v1h-1zM18 5h1v1h-1zM19 5h1v1h-1zM20 5h1v1h-1zM22 5h1v1h-1zM26 5h1v1h-1zM32 5h1v1h-1z'
      'M0 6h1v1h-1zM1 6h1v1h-1zM2 6h1v1h-1zM3 6h1v1h-1zM4 6h1v1h-1zM5 6h1v1h-1zM6 6h1v1h-1zM8 6h1v1h-1zM10 6h1v1h-1zM12 6h1v1h-1zM14 6h1v1h-1zM16 6h1v1h-1zM18 6h1v1h-1zM20 6h1v1h-1zM22 6h1v1h-1zM24 6h1v1h-1zM26 6h1v1h-1zM27 6h1v1h-1zM28 6h1v1h-1zM29 6h1v1h-1zM30 6h1v1h-1zM31 6h1v1h-1zM32 6h1v1h-1z'
      'M8 7h1v1h-1zM10 7h1v1h-1zM11 7h1v1h-1zM12 7h1v1h-1zM14 7h1v1h-1zM17 7h1v1h-1zM20 7h1v1h-1zM21 7h1v1h-1zM23 7h1v1h-1z'
      'M0 8h1v1h-1zM4 8h1v1h-1zM6 8h1v1h-1zM7 8h1v1h-1zM8 8h1v1h-1zM12 8h1v1h-1zM15 8h1v1h-1zM17 8h1v1h-1zM20 8h1v1h-1zM22 8h1v1h-1zM24 8h1v1h-1zM25 8h1v1h-1zM26 8h1v1h-1zM27 8h1v1h-1zM28 8h1v1h-1zM29 8h1v1h-1zM32 8h1v1h-1z'
      'M2 9h1v1h-1zM3 9h1v1h-1zM4 9h1v1h-1zM11 9h1v1h-1zM12 9h1v1h-1zM15 9h1v1h-1zM16 9h1v1h-1zM17 9h1v1h-1zM18 9h1v1h-1zM25 9h1v1h-1zM27 9h1v1h-1zM29 9h1v1h-1zM30 9h1v1h-1zM31 9h1v1h-1z'
      'M2 10h1v1h-1zM6 10h1v1h-1zM9 10h1v1h-1zM11 10h1v1h-1zM12 10h1v1h-1zM13 10h1v1h-1zM14 10h1v1h-1zM15 10h1v1h-1zM16 10h1v1h-1zM18 10h1v1h-1zM21 10h1v1h-1zM23 10h1v1h-1zM25 10h1v1h-1zM26 10h1v1h-1zM28 10h1v1h-1zM31 10h1v1h-1z'
      'M0 11h1v1h-1zM1 11h1v1h-1zM2 11h1v1h-1zM3 11h1v1h-1zM4 11h1v1h-1zM5 11h1v1h-1zM10 11h1v1h-1zM11 11h1v1h-1zM13 11h1v1h-1zM15 11h1v1h-1zM16 11h1v1h-1zM19 11h1v1h-1zM20 11h1v1h-1zM21 11h1v1h-1zM23 11h1v1h-1zM24 11h1v1h-1zM26 11h1v1h-1zM27 11h1v1h-1zM32 11h1v1h-1z'
      'M1 12h1v1h-1zM3 12h1v1h-1zM6 12h1v1h-1zM8 12h1v1h-1zM12 12h1v1h-1zM13 12h1v1h-1zM16 12h1v1h-1zM19 12h1v1h-1zM20 12h1v1h-1zM21 12h1v1h-1zM22 12h1v1h-1zM24 12h1v1h-1zM26 12h1v1h-1zM28 12h1v1h-1zM29 12h1v1h-1zM31 12h1v1h-1zM32 12h1v1h-1z'
      'M13 13h1v1h-1zM14 13h1v1h-1zM17 13h1v1h-1zM18 13h1v1h-1zM21 13h1v1h-1zM22 13h1v1h-1zM23 13h1v1h-1zM27 13h1v1h-1zM30 13h1v1h-1zM31 13h1v1h-1z'
      'M3 14h1v1h-1zM4 14h1v1h-1zM6 14h1v1h-1zM7 14h1v1h-1zM8 14h1v1h-1zM12 14h1v1h-1zM14 14h1v1h-1zM15 14h1v1h-1zM17 14h1v1h-1zM18 14h1v1h-1zM20 14h1v1h-1zM23 14h1v1h-1zM25 14h1v1h-1zM28 14h1v1h-1zM31 14h1v1h-1z'
      'M0 15h1v1h-1zM2 15h1v1h-1zM3 15h1v1h-1zM8 15h1v1h-1zM13 15h1v1h-1zM15 15h1v1h-1zM16 15h1v1h-1zM17 15h1v1h-1zM18 15h1v1h-1zM21 15h1v1h-1zM23 15h1v1h-1zM24 15h1v1h-1zM25 15h1v1h-1zM26 15h1v1h-1zM28 15h1v1h-1zM29 15h1v1h-1zM32 15h1v1h-1z'
      'M1 16h1v1h-1zM4 16h1v1h-1zM6 16h1v1h-1zM7 16h1v1h-1zM8 16h1v1h-1zM9 16h1v1h-1zM10 16h1v1h-1zM11 16h1v1h-1zM17 16h1v1h-1zM19 16h1v1h-1zM20 16h1v1h-1zM21 16h1v1h-1zM24 16h1v1h-1zM26 16h1v1h-1zM28 16h1v1h-1z'
      'M0 17h1v1h-1zM1 17h1v1h-1zM3 17h1v1h-1zM4 17h1v1h-1zM7 17h1v1h-1zM9 17h1v1h-1zM11 17h1v1h-1zM12 17h1v1h-1zM15 17h1v1h-1zM18 17h1v1h-1zM22 17h1v1h-1zM25 17h1v1h-1zM27 17h1v1h-1zM29 17h1v1h-1zM30 17h1v1h-1z'
      'M1 18h1v1h-1zM3 18h1v1h-1zM4 18h1v1h-1zM6 18h1v1h-1zM11 18h1v1h-1zM12 18h1v1h-1zM13 18h1v1h-1zM14 18h1v1h-1zM15 18h1v1h-1zM17 18h1v1h-1zM22 18h1v1h-1zM23 18h1v1h-1zM31 18h1v1h-1z'
      'M0 19h1v1h-1zM1 19h1v1h-1zM3 19h1v1h-1zM7 19h1v1h-1zM8 19h1v1h-1zM10 19h1v1h-1zM12 19h1v1h-1zM15 19h1v1h-1zM17 19h1v1h-1zM18 19h1v1h-1zM19 19h1v1h-1zM20 19h1v1h-1zM21 19h1v1h-1zM23 19h1v1h-1zM25 19h1v1h-1zM26 19h1v1h-1zM27 19h1v1h-1zM28 19h1v1h-1z'
      'M0 20h1v1h-1zM1 20h1v1h-1zM5 20h1v1h-1zM6 20h1v1h-1zM7 20h1v1h-1zM8 20h1v1h-1zM9 20h1v1h-1zM10 20h1v1h-1zM11 20h1v1h-1zM13 20h1v1h-1zM14 20h1v1h-1zM18 20h1v1h-1zM20 20h1v1h-1zM21 20h1v1h-1zM24 20h1v1h-1zM26 20h1v1h-1zM28 20h1v1h-1zM29 20h1v1h-1zM32 20h1v1h-1z'
      'M0 21h1v1h-1zM1 21h1v1h-1zM5 21h1v1h-1zM9 21h1v1h-1zM10 21h1v1h-1zM16 21h1v1h-1zM21 21h1v1h-1zM23 21h1v1h-1zM25 21h1v1h-1zM27 21h1v1h-1zM29 21h1v1h-1zM31 21h1v1h-1zM32 21h1v1h-1z'
      'M2 22h1v1h-1zM3 22h1v1h-1zM6 22h1v1h-1zM7 22h1v1h-1zM9 22h1v1h-1zM12 22h1v1h-1zM13 22h1v1h-1zM14 22h1v1h-1zM16 22h1v1h-1zM17 22h1v1h-1zM18 22h1v1h-1zM20 22h1v1h-1zM22 22h1v1h-1zM23 22h1v1h-1zM26 22h1v1h-1zM29 22h1v1h-1zM31 22h1v1h-1z'
      'M2 23h1v1h-1zM11 23h1v1h-1zM12 23h1v1h-1zM13 23h1v1h-1zM14 23h1v1h-1zM17 23h1v1h-1zM18 23h1v1h-1zM20 23h1v1h-1zM21 23h1v1h-1zM22 23h1v1h-1zM23 23h1v1h-1zM27 23h1v1h-1zM28 23h1v1h-1zM29 23h1v1h-1zM31 23h1v1h-1z'
      'M0 24h1v1h-1zM1 24h1v1h-1zM2 24h1v1h-1zM3 24h1v1h-1zM6 24h1v1h-1zM8 24h1v1h-1zM10 24h1v1h-1zM12 24h1v1h-1zM15 24h1v1h-1zM17 24h1v1h-1zM18 24h1v1h-1zM19 24h1v1h-1zM20 24h1v1h-1zM21 24h1v1h-1zM24 24h1v1h-1zM25 24h1v1h-1zM26 24h1v1h-1zM27 24h1v1h-1zM28 24h1v1h-1zM32 24h1v1h-1z'
      'M8 25h1v1h-1zM9 25h1v1h-1zM12 25h1v1h-1zM13 25h1v1h-1zM14 25h1v1h-1zM15 25h1v1h-1zM16 25h1v1h-1zM17 25h1v1h-1zM18 25h1v1h-1zM24 25h1v1h-1zM28 25h1v1h-1zM30 25h1v1h-1z'
      'M0 26h1v1h-1zM1 26h1v1h-1zM2 26h1v1h-1zM3 26h1v1h-1zM4 26h1v1h-1zM5 26h1v1h-1zM6 26h1v1h-1zM8 26h1v1h-1zM10 26h1v1h-1zM11 26h1v1h-1zM13 26h1v1h-1zM14 26h1v1h-1zM15 26h1v1h-1zM16 26h1v1h-1zM18 26h1v1h-1zM20 26h1v1h-1zM21 26h1v1h-1zM22 26h1v1h-1zM24 26h1v1h-1zM26 26h1v1h-1zM28 26h1v1h-1zM29 26h1v1h-1zM30 26h1v1h-1zM31 26h1v1h-1z'
      'M0 27h1v1h-1zM6 27h1v1h-1zM9 27h1v1h-1zM10 27h1v1h-1zM12 27h1v1h-1zM13 27h1v1h-1zM14 27h1v1h-1zM15 27h1v1h-1zM21 27h1v1h-1zM22 27h1v1h-1zM23 27h1v1h-1zM24 27h1v1h-1zM28 27h1v1h-1zM31 27h1v1h-1zM32 27h1v1h-1z'
      'M0 28h1v1h-1zM2 28h1v1h-1zM3 28h1v1h-1zM4 28h1v1h-1zM6 28h1v1h-1zM8 28h1v1h-1zM10 28h1v1h-1zM11 28h1v1h-1zM12 28h1v1h-1zM16 28h1v1h-1zM20 28h1v1h-1zM21 28h1v1h-1zM22 28h1v1h-1zM24 28h1v1h-1zM25 28h1v1h-1zM26 28h1v1h-1zM27 28h1v1h-1zM28 28h1v1h-1zM31 28h1v1h-1zM32 28h1v1h-1z'
      'M0 29h1v1h-1zM2 29h1v1h-1zM3 29h1v1h-1zM4 29h1v1h-1zM6 29h1v1h-1zM10 29h1v1h-1zM11 29h1v1h-1zM12 29h1v1h-1zM14 29h1v1h-1zM18 29h1v1h-1zM22 29h1v1h-1zM24 29h1v1h-1zM26 29h1v1h-1zM27 29h1v1h-1zM30 29h1v1h-1z'
      'M0 30h1v1h-1zM2 30h1v1h-1zM3 30h1v1h-1zM4 30h1v1h-1zM6 30h1v1h-1zM9 30h1v1h-1zM12 30h1v1h-1zM13 30h1v1h-1zM14 30h1v1h-1zM15 30h1v1h-1zM17 30h1v1h-1zM21 30h1v1h-1zM22 30h1v1h-1zM25 30h1v1h-1zM26 30h1v1h-1zM28 30h1v1h-1zM29 30h1v1h-1z'
      'M0 31h1v1h-1zM6 31h1v1h-1zM9 31h1v1h-1zM10 31h1v1h-1zM11 31h1v1h-1zM12 31h1v1h-1zM13 31h1v1h-1zM14 31h1v1h-1zM15 31h1v1h-1zM16 31h1v1h-1zM17 31h1v1h-1zM19 31h1v1h-1zM21 31h1v1h-1zM22 31h1v1h-1zM23 31h1v1h-1zM24 31h1v1h-1zM25 31h1v1h-1z'
      'M0 32h1v1h-1zM1 32h1v1h-1zM2 32h1v1h-1zM3 32h1v1h-1zM4 32h1v1h-1zM5 32h1v1h-1zM6 32h1v1h-1zM8 32h1v1h-1zM12 32h1v1h-1zM13 32h1v1h-1zM17 32h1v1h-1zM19 32h1v1h-1zM20 32h1v1h-1zM21 32h1v1h-1zM22 32h1v1h-1zM24 32h1v1h-1zM26 32h1v1h-1zM27 32h1v1h-1zM28 32h1v1h-1zM29 32h1v1h-1zM32 32h1v1h-1z';

  static Map<String, dynamic> patientSessionProfile({
    required bool respondedToday,
  }) =>
      patientProfileJson(patients.first, respondedToday: respondedToday);

  static Map<String, dynamic> patientProfileJson(
    DemoPatientSpec p, {
    bool? respondedToday,
  }) =>
      {
        'email': p.email,
        'name': p.name,
        'surname': p.surname,
        'user_type': 'patient',
        if (respondedToday != null) 'already_responded_today': respondedToday,
        'role': {
          'ailments': p.ailments,
          'gender': p.gender,
          'age': p.age,
          'treatments': p.treatments,
          'height_cm': p.heightCm,
          'weight_kg': p.weightKg,
          'doctors': [demoDoctorEmail],
        },
      };
}
