// The landing's texts against the design's own pairs, letter by letter.
import 'package:bitsxlamarato_frontend_2025/l10n/landing_strings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Copied from the design: D594-619, D670-672 and D691-705, and the pairs its
/// script writes at D711, D712 and D723.
const _design = <(String, String)>{
  ('Quan costa seguir el fil,', 'When it’s hard to keep the thread,'),
  ('pausa', 'pause'),
  ('NeuroSight escolta.', 'NeuroSight listens.'),
  ('Detecta i segueix el dèficit cognitiu relacionat amb el càncer, la boira mental. El pacient parla, juga i fa un diari des de casa.', 'It detects and tracks cancer-related cognitive deficit, known as brain fog. The patient talks, plays and keeps a diary at home.'),
  ('Demo pacient', 'Patient demo'),
  ('Demo doctor', 'Doctor demo'),
  ('La boira mental és freqüent i costa d’explicar a la consulta', 'Brain fog is common, and hard to explain at an appointment'),
  ('Entre el 15% i el 50% dels pacients amb càncer experimenten dèficit cognitiu. Afecta la memòria, l’atenció i la parla.', 'Between 15% and 50% of cancer patients experience cognitive deficit. It affects memory, attention and speech.'),
  ('De cada 20 pacients amb càncer, entre 3 i 10 experimenten dèficit cognitiu.', 'Of every 20 cancer patients, between 3 and 10 experience cognitive deficit.'),
  ('fins a 10 de cada 20', 'up to 10 in 20'),
  ('3 de cada 20', '3 in 20'),
  ('i fins a 7 més', 'and up to 7 more'),
  ('Els altres 10, sense dèficit cognitiu', 'The other 10, without cognitive deficit'),
  ('Què mesurem en la parla', 'What we measure in speech'),
  ('Frase d’exemple.', 'An example sentence, in Catalan.'),
  ('Tria una mètrica i veuràs en quines paraules es fixa.', 'Choose a metric to see which words it looks at.'),
  ('Veure les nou mètriques', 'See the nine metrics'),
  ('Com funciona', 'How it works'),
  ('L’equip', 'The team'),
  ('Som LMLG. Vam crear NeuroSight a la hackató BitsxLaMarató 2025.', 'We are LMLG. We built NeuroSight at the BitsxLaMarató 2025 hackathon.'),
  ('Prova-ho amb dades de mostra. No cal cap compte, i el que facis a la demo no surt del teu dispositiu.', 'Try it with sample data. No account needed, and what you do in the demo stays on your device.'),
  ('Tecnologies utilitzades', 'Technologies used'),
  ('Entra amb un compte', 'Sign in with an account'),
  ('Les nou mètriques', 'The nine metrics'),
  ('Tanca', 'Close'),
  ('Ràtio P/S', 'P/N Ratio'),
  ('Pronoms vs. substantius, indicador primerenc d’anòmia. Aquí, «allò» ocupa el lloc de «cafetera».', 'Pronouns vs. nouns, an early indicator of anomia. Here, “allò” (that thing) stands in for “coffee maker”.'),
  ('Densitat d’Idees', 'Idea Density'),
  ('Informació útil en relació al total de paraules emeses. Aquí, poques paraules porten el contingut.', 'Useful information relative to total words produced. Here, only a few words carry the content.'),
  ('Complexitat Sintàctica', 'Syntactic Complexity'),
  ('Longitud mitjana de la frase i estructura gramatical. Aquí, una sola frase de 12 paraules.', 'Average sentence length and grammatical structure. Here, a single 12-word sentence.'),
  ('Què diu', 'What is said'),
  ('Coherència Semàntica', 'Semantic Coherence'),
  ('Mesura si les oracions consecutives mantenen el fil argumental.', 'Measures whether consecutive sentences maintain the same thread.'),
  ('Desviació Semàntica', 'Semantic Deviation'),
  ('Distància vectorial entre el tema sol·licitat i el discurs real.', 'Vector distance between the requested topic and actual speech.'),
  ('Informació útil en relació al total de paraules emeses.', 'Useful information relative to total words produced.'),
  ('Amb quines paraules', 'In which words'),
  ('Pronoms vs. substantius, indicador primerenc d’anòmia.', 'Pronouns vs. nouns, an early indicator of anomia.'),
  ('Riquesa Lèxica (TTR)', 'Lexical Richness (TTR)'),
  ('Diversitat de vocabulari: paraules úniques / total de paraules.', 'Vocabulary diversity: unique words / total words.'),
  ('Longitud mitjana de la frase i estructura gramatical.', 'Average sentence length and grammatical structure.'),
  ('A quin ritme', 'At what pace'),
  ('Fluïdesa Verbal', 'Verbal Fluency'),
  ('Continuïtat i ritme del discurs sense interrupcions atípiques.', 'Speech continuity and rhythm without atypical interruptions.'),
  ('Pauses i Vacil·lacions', 'Pauses & Hesitations'),
  ('Silencis llargs i muletilles de dubte que reflecteixen esforç cognitiu.', 'Long silences and filler words reflecting cognitive effort.'),
  ('Velocitat (WPM)', 'Speed (WPM)'),
  ('Paraules per minut. La ralentització indica boira mental.', 'Words per minute. A slowdown indicates brain fog.'),
  ('Erik Batiste', 'Erik Batiste'),
  ('DevOps & Backend', 'DevOps & Backend'),
  ('Infraestructura, CI/CD, contenidorització i integració de serveis al núvol.', 'Infrastructure, CI/CD, containerisation and cloud service integration.'),
  ('Oriol Orbea', 'Oriol Orbea'),
  ('Backend & Full Stack', 'Backend & Full Stack'),
  ('Arquitectura del backend amb Python/Flask, API RESTful i integració Frontend.', 'Backend architecture with Python/Flask, RESTful API and Frontend integration.'),
  ('Ernest Rull', 'Ernest Rull'),
  ('Lead Frontend', 'Lead Frontend'),
  ('Arquitectura UI amb Flutter, tests cognitius gamificats i sistema de rols.', 'UI architecture with Flutter, gamified cognitive tests and role system.'),
  ('Kaleb Grove', 'Kaleb Grove'),
  ('Frontend & Games', 'Frontend & Games'),
  ('Disseny d’interfície, jocs interactius i experiència d’usuari amb Flutter.', 'Interface design, interactive games and user experience with Flutter.'),
  ('Aplicació', 'App'),
  ('Flutter', 'Flutter'),
  ('UI multiplataforma', 'Cross-platform UI'),
  ('Dart', 'Dart'),
  ('Llenguatge de l’app', 'App language'),
  ('Servidor', 'Server'),
  ('Python', 'Python'),
  ('Backend i NLP', 'Backend & NLP'),
  ('Flask', 'Flask'),
  ('Servidor API REST', 'REST API server'),
  ('PostgreSQL', 'PostgreSQL'),
  ('Persistència de dades', 'Data persistence'),
  ('Anàlisi', 'Analysis'),
  ('Whisper', 'Whisper'),
  ('Veu a text', 'Speech-to-text'),
  ('NLP Engine', 'NLP Engine'),
  ('9 mètriques lingüístiques', '9 linguistic metrics'),
  ('Gemini', 'Gemini'),
  ('Anàlisi cognitiva', 'Cognitive analysis'),
  ('Azure OpenAI', 'Azure OpenAI'),
  ('Recomanacions IA', 'AI recommendations'),
  ('Desplegament', 'Deployment'),
  ('Docker', 'Docker'),
  ('Contenidorització', 'Containerisation'),
  ('GitHub Actions', 'GitHub Actions'),
  ('Pipelines CI/CD', 'CI/CD pipelines'),
  ('Cloud Deploy', 'Cloud Deploy'),
  ('Allotjament en producció', 'Production hosting'),
  ('Inici', 'Start'),
  ('La boira', 'The fog'),
  ('La parla', 'Speech'),
  ('El pacient parla', 'The patient talks'),
  ('Cada dia respon una pregunta en veu alta. La gravació es converteix en text i en nou mètriques del llenguatge.', 'Each day they answer a question out loud. The recording becomes text and nine language metrics.'),
  ('Juga', 'They play'),
  ('Memory, Wordle, Sudoku, ordenació i el test de Stroop mesuren la memòria i l’atenció.', 'Memory, Wordle, Sudoku, sorting and the Stroop test measure memory and attention.'),
  ('Ho explica al diari', 'They tell the diary'),
  ('El diari recull com s’ha sentit aquell dia, amb les seves paraules.', 'The diary records how they felt that day, in their own words.'),
  ('El metge veu el canvi', 'The doctor sees the change'),
  ('Tot arriba a un sol perfil per pacient, amb gràfics i un informe en PDF que inclou una interpretació feta amb IA.', 'Everything reaches one profile per patient, with charts and a PDF report that includes an AI interpretation.'),
  ('Puntuació global per setmana, dades de mostra', 'Overall score by week, sample data'),
  ('punts', 'points'),
  ('Exemple de progressió global', 'Example of overall progress'),
  ('EN', 'CA'),
  ('EN, switch to English', 'CA, canvia al català'),
  ('Torna a l’inici', 'Back to start'),
};

/// Catalan names from the design's markup with the English of plan Appendix B.
const _appendixB = <(String, String)>{
  ('Canvia entre tema clar i fosc', 'Switch between light and dark theme'),
  ('Seccions', 'Sections'),
  ('Mètriques d’aquesta frase', 'Metrics of this sentence'),
};

void main() {
  test('every text is there in both languages', () {
    for (final entry in landingStrings.entries) {
      final (ca, en) = entry.value;
      expect(ca.trim(), isNotEmpty, reason: entry.key);
      expect(en.trim(), isNotEmpty, reason: entry.key);
    }
  });

  test('the table holds the design’s pairs and nothing else', () {
    expect(landingStrings.values.toSet(), {..._design, ..._appendixB});
  });

  test('the two sentences the owner is asked about ship as approved', () {
    expect(landingText('heroText', 'ca'), startsWith('Detecta i segueix'));
    expect(landingText('metric9Text', 'en'),
        'Words per minute. A slowdown indicates brain fog.');
  });
}
