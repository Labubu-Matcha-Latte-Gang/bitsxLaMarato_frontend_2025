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
];
