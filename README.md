<div align="center">
  <img src="assets/logos/logo-text-blau.png" alt="logo" width="200" height="auto" />
  <h1>bitsxLaMarató 2025 - Frontend</h1>
  
  <p>
    Frontend de l'aplicació per a la gestió de pacients i activitats, desenvolupat per a l'esdeveniment BitsxLaMarató 2025.
  </p>
  
  <h4>
    <a href="https://github.com/Labubu-Matcha-Latte-Gang/bitsxLaMarato_frontend_2025/issues/">Informar d'un error</a>
    <span> · </span>
    <a href="https://github.com/Labubu-Matcha-Latte-Gang/bitsxLaMarato_frontend_2025/issues/">Sol·licitar una funcionalitat</a>
    <span> · </span>
    <a href="https://github.com/Labubu-Matcha-Latte-Gang/bitsxLaMarato_frontend_2025/pulls">Contribuir</a>
  </h4>
</div>

<!-- Captures de pantalla -->

<br />

## Sobre el Projecte

Aquest repositori conté el codi font del client (frontend) per a l'aplicació de **bitsxLaMarató 2025**. L'objectiu principal és proporcionar una interfície d'usuari intuïtiva i accessible perquè pacients i metges puguin interactuar amb el sistema de seguiment de la salut en el context de La Marató de TV3.

L'aplicació està feta amb Flutter i es publica per a web i Android. El repositori també té les carpetes d'iOS, Windows, Linux i macOS, però aquests builds no s'han comprovat.

### Tecnologies principals

*   **Flutter 3.27.1** i **Dart**: la versió que fan servir els workflows i els contenidors.
*   **http**: Per a la comunicació amb l'API REST del backend.
*   **shared_preferences** i **flutter_secure_storage**: Per desar les preferències i la sessió.
*   **record**: Per gravar la veu.
*   **flutter_test** i **Playwright**: Per als tests unitaris, de widgets i al navegador.

## Demo

A la pàgina d'inici i a la d'inici de sessió hi ha els botons **Demo pacient** i **Demo doctor**. No cal cap compte. La demo fa servir dades de mostra que es guarden a la memòria: no crida el backend ni cap servei extern i no fa servir el micròfon. En recarregar la pàgina continues a la demo, però els canvis es perden.

## Com començar

### Prerequisits

*   **Flutter SDK** 3.27.1. Pots seguir la [guia oficial d'instal·lació](https://docs.flutter.dev/get-started/install).
*   O bé **Docker**, si no vols instal·lar Flutter.
*   Per a Android, Java 17 i l'Android SDK.

### Instal·lació

```bash
git clone https://github.com/Labubu-Matcha-Latte-Gang/bitsxLaMarato_frontend_2025.git
cd bitsxLaMarato_frontend_2025
flutter pub get
```

### Adreça del backend

S'indica en compilar o executar amb `--dart-define=API_URL=<API_URL>`. Per defecte és `http://localhost:5000` (`lib/config.dart`). La demo no en necessita cap.

## Ús

### Web

```bash
flutter run -d web-server --web-port 8080 --dart-define=API_URL=http://localhost:5000
```

Obre `http://localhost:8080` al navegador.

Per compilar la versió de producció (queda a `build/web`):

```bash
flutter build web --release --no-tree-shake-icons --no-web-resources-cdn --dart-define=API_URL=<API_URL>
```

### Android

```bash
flutter build apk --release --dart-define=API_URL=<API_URL>
```

L'APK queda a `build/app/outputs/flutter-apk/app-release.apk`. Cal Android 8.0 o superior.

### Contenidors

La imatge de producció (`DockerfileProd`) compila la web i la serveix amb nginx:

```bash
docker build -f DockerfileProd --build-arg API_URL=<API_URL> -t neurosight-web .
docker run -d -p 8080:80 neurosight-web
```

La política de seguretat de `security-headers.conf` només deixa connectar amb l'origen que hi ha escrit a `connect-src`. Si `API_URL` és un altre, canvia-hi l'origen abans de compilar la imatge.

Per desenvolupar (`DockerfileDev`), crea un fitxer `.env` amb la línia `API_URL=http://localhost:5000` i executa:

```bash
docker compose -f docker-compose-dev.yml up --build
```

A Windows, `start.ps1` ofereix un menú per a aquestes tasques. La seva opció de producció fa servir `docker-compose.yml`, que ara mateix busca un `Dockerfile` que no existeix: fes servir les ordres de `docker build` de dalt.

### Build de QA

Serveix per als tests de disposició i per revisar pantalles. No s'ha de publicar.

```bash
flutter build web --release --no-tree-shake-icons --no-web-resources-cdn --dart-define=API_URL=<API_URL> --dart-define=QA=true --dart-define=DEMO_NOW=2025-12-22T12:00
```

*   `QA=true` activa els estats de prova amb `?qa=` (per exemple, `#/activities/sudoku?level=easy&qa=mid` dins la demo de pacient) i fa que l'atzar dels jocs sigui sempre igual.
*   `DEMO_NOW` fixa la data i l'hora de les dades de la demo, dels jocs i de les pantalles del metge.

## Tests

### Unitaris i de widgets

```bash
flutter analyze --no-fatal-infos --fatal-warnings
flutter test
```

### Al navegador

Els tests de Playwright són a `e2e/`. Tenen dos projectes: `prod`, sobre la versió de producció, i `qa`, sobre el build de QA. No cal cap backend, però el build s'ha de fer amb el mateix `API_URL` que apareix a `.github/workflows/checks.yml`.

Amb el build de producció fet, serveix-lo i executa `prod` (ordres per a bash):

```bash
docker run -d --name neurosight-e2e -p 4431:80 -v "$PWD/build/web:/usr/share/nginx/html:ro" -v "$PWD/nginx.conf:/etc/nginx/conf.d/default.conf:ro" -v "$PWD/security-headers.conf:/etc/nginx/security-headers.conf:ro" nginx:alpine
cd e2e
npm ci
npx playwright install chromium-headless-shell
npx playwright test --project=prod
cd ..
docker rm -f neurosight-e2e
```

Per a `qa`, fes el build de QA, torna a engegar el contenidor amb la mateixa ordre i executa, des d'`e2e/`:

```bash
npx playwright test --project=qa
```

Els tests busquen l'aplicació a `http://localhost:4431`. Per fer servir una altra adreça, defineix la variable `APP`.

## Publicació

Els canvis a `main` despleguen la web i publiquen un APK a les Releases (vegeu `.github/workflows/`). Les pull requests passen l'anàlisi, els tests i les compilacions.

## Documentació de l'API

Aquesta aplicació consumeix l'API del backend; les crides estan resumides a [docs/API_INTEGRATION.md](docs/API_INTEGRATION.md). Pots trobar la documentació interactiva de l'API (Swagger UI) a l'endpoint `/api/docs` del servidor del backend. Si el backend s'executa localment, l'URL seria:

[http://localhost:5000/api/docs](http://localhost:5000/api/docs)

## Llicència

Distribuït sota la Llicència GPL-3.0. Consulta el fitxer `LICENSE` per a més informació.
