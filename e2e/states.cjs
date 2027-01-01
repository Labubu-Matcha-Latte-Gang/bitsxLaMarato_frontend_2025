/**
 * Screen, dialog and toast states for e2e/compare.cjs and e2e/qa/layout.spec.cjs (Plan 1.3, 5.2).
 * Tasks T15 to T43 append their rows here.
 *
 * Each row defines:
 * - name: unique state identifier
 * - app: hash route path (optionally with query, e.g. '/patient?qa=rec')
 * - role: 'patient' | 'doctor' | null (when set, addInitScript seeds sessionStorage['ns.demo'])
 * - steps?: optional actions in the app (clicks by role and name; tabs use role 'button' in Flutter)
 * - design: design hash without '#'
 * - designSteps?: optional actions in the design page (tabs use role 'tab')
 * - themes: array of 'dark' | 'light'
 * - languages: array of 'ca' | 'en'
 */
module.exports = [
  {
    name: 'landing',
    app: '/',
    role: null,
    design: 'landing',
    themes: ['dark', 'light'],
    languages: ['ca', 'en'],
  },
  // The design's address drops the section in English, so only Catalan here.
  {
    name: 'landing/boira',
    app: '/boira',
    role: null,
    design: 'landing/boira',
    themes: ['dark', 'light'],
    languages: ['ca'],
  },
  // The other places of the landing, the four steps and the three dialogs.
  ...(() => {
    const tab = (name) => ({ action: 'click', role: 'tab', name });
    const click = (name) => ({ action: 'click', role: 'button', name });
    return [
      ['landing/parla', 'parla', []],
      ['landing/com', 'com', []],
      ['landing/com/juga', 'com', [tab('Juga')]],
      ['landing/com/diari', 'com', [tab('Ho explica al diari')]],
      ['landing/com/canvi', 'com', [tab('El metge veu el canvi')]],
      ['landing/equip', 'equip', []],
      ['landing/metrics', 'parla', [click('Veure les nou mètriques')]],
      ['landing/technologies', 'equip', [click('Tecnologies utilitzades')]],
      ['landing/member', 'equip', [click(/Oriol Orbea/)]],
    ].map(([name, section, steps]) => ({
      name,
      app: `/${section}`,
      role: null,
      design: `landing/${section}`,
      steps,
      themes: ['dark', 'light'],
      languages: ['ca'],
    }));
  })(),
  {
    name: 'auth',
    app: '/auth',
    role: null,
    design: 'auth',
    themes: ['dark', 'light'],
    languages: ['ca'],
  },
  {
    name: 'auth/error',
    app: '/auth',
    role: null,
    steps: [{ action: 'click', role: 'button', name: 'Inicia sessió' }],
    design: 'auth/error',
    designSteps: [],
    themes: ['dark', 'light'],
    languages: ['ca'],
  },
  {
    name: 'auth/register',
    app: '/auth/register',
    role: null,
    design: 'auth/register',
    themes: ['dark', 'light'],
    languages: ['ca'],
  },
  {
    name: 'auth/details',
    app: '/auth/register',
    role: null,
    steps: [
      { action: 'click', role: 'button', name: 'Continua' },
      { action: 'wait', ms: 150 },
      { action: 'fill', label: 'Nom', value: 'Anna' },
      { action: 'fill', label: 'Cognoms', value: 'Puig' },
      { action: 'fill', label: 'Email', value: 'anna@exemple.cat' },
      { action: 'fill', label: 'Contrasenya', value: 'Strong12' },
      { action: 'wait', ms: 150 },
      { action: 'click', role: 'button', name: 'Continua' },
    ],
    design: 'auth/details',
    designSteps: [],
    themes: ['dark', 'light'],
    languages: ['ca'],
  },
  {
    name: 'd-out',
    app: '/patient',
    role: 'patient',
    steps: [
      { action: 'click', role: 'button', name: 'Més', maxWidth: 839 },
      { action: 'click', role: 'button', name: 'Tanca la sessió' },
    ],
    design: 'patient',
    themes: ['dark', 'light'],
    languages: ['ca'],
  },
  {
    name: 'd-more',
    app: '/patient',
    role: 'patient',
    sizes: ['768x1024', '390x844', '360x740'],
    steps: [{ action: 'click', role: 'button', name: 'Més' }],
    design: 'patient',
    themes: ['dark', 'light'],
    languages: ['ca'],
  },

  ...['', 'rec', 'sending', 'denied', 'done'].map((state) => ({
    name: ['patient', state].filter(Boolean).join('/'),
    app: state ? `/patient?qa=${state}` : '/patient',
    role: 'patient',
    design: ['patient', state].filter(Boolean).join('/'),
    themes: ['dark', 'light'],
    languages: ['ca'],
  })),

  ...['', 'rec', 'done'].map((state) => ({
    name: ['diary', state].filter(Boolean).join('/'),
    app: state ? `/diary?qa=${state}` : '/diary',
    role: 'patient',
    design: ['diary', state].filter(Boolean).join('/'),
    themes: ['dark', 'light'],
    languages: ['ca'],
  })),

  ...[
    ['game', '/activities/memory-animals'],
    ['memory-monuments', '/activities/memory-monuments'],
  ].flatMap(([design, app]) =>
    ['', 'mid', 'won'].map((state) => ({
      name: [design, state].filter(Boolean).join('/'),
      app: state ? `${app}?qa=${state}` : app,
      role: 'patient',
      design: [design, state].filter(Boolean).join('/'),
      themes: ['dark', 'light'],
      languages: ['ca'],
    }))),

  // The design fills `med` and `hard` like `mid`.
  ...[
    ['', 'easy', ''],
    ['mid', 'easy', 'mid'],
    ['med', 'med', 'mid'],
    ['hard', 'hard', 'mid'],
    ['check', 'easy', 'check'],
    ['won', 'easy', 'won'],
  ].map(([state, level, qa]) => ({
    name: ['sudoku', state].filter(Boolean).join('/'),
    app: `/activities/sudoku?level=${level}${qa && `&qa=${qa}`}`,
    role: 'patient',
    design: ['sudoku', state].filter(Boolean).join('/'),
    themes: ['dark', 'light'],
    languages: ['ca'],
  })),

  // The empty state is the introduction.
  ...[
    ['', 'easy', ''],
    ['mid', 'easy', 'mid'],
    ['med', 'med', 'mid'],
    ['hard', 'hard', 'mid'],
    ['won', 'easy', 'won'],
    ['lost', 'easy', 'lost'],
  ].map(([state, level, qa]) => ({
    name: ['wordle', state].filter(Boolean).join('/'),
    app: `/activities/wordle?level=${level}${qa && `&qa=${qa}`}`,
    role: 'patient',
    design: ['wordle', state].filter(Boolean).join('/'),
    themes: ['dark', 'light'],
    languages: ['ca'],
  })),

  // The empty state is the introduction. The design has no hash for its two
  // toasts: the same clicks from `mid` show them on both sides.
  ...[
    ['', 'guided', '', ''],
    ['mid', 'guided', 'mid', 'mid'],
    ['std', 'std', 'mid', 'std'],
    ['flex', 'flex', 'mid', 'flex'],
    ['won', 'guided', 'won', 'won'],
    ['timeout', 'flex', 'timeout', 'timeout'],
    ['warning', 'guided', 'mid', 'mid', 2],
    ['hint', 'guided', 'mid', 'mid', 3],
  ].map(([state, level, qa, design, clicks = 0]) => ({
    name: ['sorting', state].filter(Boolean).join('/'),
    app: `/activities/sorting?level=${level}${qa && `&qa=${qa}`}`,
    role: 'patient',
    design: ['sorting', design].filter(Boolean).join('/'),
    steps: [
      'Triangle, vermell, 1 símbol',
      'Quadrat, turquesa, 2 símbols',
      'Estrella, groc, 4 símbols',
    ].slice(0, clicks).map((name) => ({ action: 'click', role: 'button', name })),
    themes: ['dark', 'light'],
    languages: ['ca'],
  })),

  // The empty state is the introduction. The design has no time over: its
  // result dialog is the one after the last item, so it stands beside `won`.
  ...[
    ['', ''],
    ['mid', 'mid'],
    ['won', 'won'],
    ['timeout', 'won'],
  ].map(([state, design]) => ({
    name: ['stroop', state].filter(Boolean).join('/'),
    app: state ? `/tests/stroop?qa=${state}` : '/tests/stroop',
    role: 'patient',
    design: ['stroop', design].filter(Boolean).join('/'),
    themes: ['dark', 'light'],
    languages: ['ca'],
  })),

  ...['', 'loading', 'empty', 'error'].map((state) => ({
    name: ['recommended', state].filter(Boolean).join('/'),
    app: state ? `/recommended?qa=${state}` : '/recommended',
    role: 'patient',
    design: ['recommended', state].filter(Boolean).join('/'),
    themes: ['dark', 'light'],
    languages: ['ca'],
  })),

  ...['', 'back', 'loading', 'empty'].map((state) => ({
    name: ['superat', state].filter(Boolean).join('/'),
    app: state ? `/superat?qa=${state}` : '/superat',
    role: 'patient',
    design: ['superat', state].filter(Boolean).join('/'),
    themes: ['dark', 'light'],
    languages: ['ca'],
  })),

  ...[
    ['', '/activities', 'activities', []],
    ['tests', '/tests', 'activities/tests', []],
    ['loading', '/activities?qa=loading', 'activities/loading', []],
    ['empty', '/activities?qa=empty', 'activities/empty', []],
    ['error', '/activities?qa=error', 'activities/error', []],
    ['family', '/activities', 'activities', [
      { action: 'click', role: 'button', name: 'Memory' },
    ]],
    ['unavailable', '/tests', 'activities/tests', [
      { action: 'click', role: 'button', name: 'Memoritzar seqüències' },
    ]],
  ].map(([state, app, design, steps]) => ({
    name: ['catalogue', state].filter(Boolean).join('/'),
    app,
    role: 'patient',
    design,
    steps,
    themes: ['dark', 'light'],
    languages: ['ca'],
  })),

  // The code is made on a press; the design's empty state is the one with it.
  ...[
    ['', '/qr', [{ action: 'click', role: 'button', name: 'Genera el QR' }]],
    ['new', '/qr', []],
    ['loading', '/qr?qa=loading', []],
    ['error', '/qr?qa=error', []],
    ['colors', '/qr?qa=colors', []],
  ].map(([state, app, steps]) => ({
    name: ['qr', state].filter(Boolean).join('/'),
    app,
    role: 'patient',
    // The prototype has no address for its loading and no error at all.
    design: ['loading', 'error'].includes(state) ? 'qr/new' : ['qr', state].filter(Boolean).join('/'),
    steps,
    designSteps: [],
    themes: ['dark', 'light'],
    languages: ['ca'],
  })),
  // The design has no loading and no failure of its own for the doctor's list.
  ...(() => {
    const tick = (name) => ({ action: 'click', role: 'checkbox', name: `Selecciona ${name} per comparar` });
    const type = (value) => ({ action: 'fill', role: 'textbox', value });
    return [
      ['', '/doctor', []],
      ['look', '/doctor', [{ action: 'click', role: 'switch', name: 'Per revisar (' }], 'look', []],
      ['search', '/doctor', [type('pro')]],
      ['nomatch', '/doctor', [type('zzz')], '', [{ ...type('zzz'), role: 'searchbox' }]],
      ['compare', '/doctor', [tick('Demo Pacient'), tick('Maria Exemple')], 'compare', [{ action: 'click', role: 'button', name: /^Tanca$/ }]],
      ['empty', '/doctor?qa=empty', [], 'empty'],
      ['loading', '/doctor?qa=loading', [], ''],
      ['error', '/doctor?qa=error', [], ''],
    ].map(([state, app, steps, design = state, designSteps = []]) => ({
      name: ['doctor', state].filter(Boolean).join('/'),
      app,
      role: 'doctor',
      design: ['doctor', design].filter(Boolean).join('/'),
      steps,
      designSteps,
      themes: ['dark', 'light'],
      languages: ['ca'],
    }));
  })(),
  // The patient page, its states, and the compare dialog of the list.
  ...(() => {
    const click = (name, role = 'button') => ({ action: 'click', role, name });
    const tick = (name) => click(`Selecciona ${name} per comparar`, 'checkbox');
    const point = { action: 'hover', role: 'img', name: /^Progressió global/, at: 0.6 };
    // The patient keys of the demo (patient_key.dart).
    const at = (key, qa) => `/doctor/patient?p=${key}${qa ? `&qa=${qa}` : ''}`;
    const demo = at('08a865c2');
    const open = (name) => click(name, 'link');
    const anna = [
      { action: 'fill', role: 'textbox', value: 'anna' },
      { action: 'wait', ms: 1200 },
      click('Afegeix Anna Prova'),
      { action: 'wait', ms: 800 },
      open('Anna Prova'),
    ];
    return [
      ['doctor/dialog', '/doctor', [tick('Demo Pacient'), tick('Maria Exemple'), click('Compara')], 'doctor/compare'],
      ['patient', demo, [], 'patient-detail'],
      ['patient/pointer', demo, [point], 'patient-detail', [point]],
      ['patient/table', demo, [click('Taula')], 'patient-detail', [click('Taula')]],
      ['patient/speed', demo, [click('Velocitat')], 'patient-detail/speed'],
      ['patient/speed-table', demo, [click('Velocitat'), click('Taula')], 'patient-detail/speed', [click('Taula')]],
      ['patient/maria', at('6c160bdb'), [], 'doctor', [open('Maria Exemple')]],
      ['patient/joan', at('7320f837'), [], 'doctor', [open('Joan Mostra')]],
      ['patient/pere', at('7bb2eb15'), [], 'doctor', [open('Pere Fictici')]],
      ['patient/nodata', '/doctor', anna, 'doctor', [{ ...anna[0], role: 'searchbox' }, ...anna.slice(2, -1), open('Anna Prova')]],
      ['patient/loading', at('08a865c2', 'loading'), [], 'patient-detail/loading'],
      ['patient/error', at('08a865c2', 'error'), [], 'patient-detail/error'],
      // The other three tabs, for the demo patient and where others differ.
      ...[['speech', 'Parla'], ['answers', 'Respostes'], ['results', 'Resultats']].flatMap(
        ([tab, label]) => [['', '08a865c2'], ['-maria', '6c160bdb'], ['-joan', '7320f837'], ['-pere', '7bb2eb15']].map(([who, key]) =>
          [`patient/${tab}${who}`, at(key), [click(label)], who ? 'doctor' : `patient-detail/${tab}`,
            who ? [open({ '-maria': 'Maria Exemple', '-joan': 'Joan Mostra', '-pere': 'Pere Fictici' }[who]), click(label, 'tab')] : []])),
      ['patient/report', demo, [click('Descarrega l’informe')], 'patient-detail',
        [click('Descarrega l’informe')]],
      ['patient/qr', demo, [click('Codi QR')], 'patient-detail', [click('Codi QR')]],
      // The design has no colour choice here: signed in only, shown by a QA build.
      ['patient/qr-colours', at('08a865c2', 'colors'), [click('Codi QR')], 'patient-detail',
        [click('Codi QR')]],
    ].map(([name, app, steps, design, designSteps = []]) => ({
      // Not 'patient': the patient's own home has that name, and compare.cjs
      // names its pictures by it.
      name: name.replace(/^patient/, 'detail'),
      app,
      role: 'doctor',
      design,
      steps,
      designSteps,
      themes: ['dark', 'light'],
      languages: ['ca'],
    }));
  })(),
];
