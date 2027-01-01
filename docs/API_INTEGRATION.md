# Integració amb l'API

Resum de les crides que fa l'aplicació al backend. La referència completa és el Swagger del backend (`/api/docs`).

El codi és a `lib/services/` (`api_service.dart`, `qr_api_service.dart`) i els models a `lib/models/`.

## Configuració

L'adreça base es defineix en compilar amb `--dart-define=API_URL=...` (per defecte, `http://localhost:5000`, a `lib/config.dart`). Totes les rutes pengen de `/api/v1`.

A la demo no es fa cap crida: les respostes surten de `lib/demo/`.

## Sessió

- El registre i l'inici de sessió retornen `access_token`. Les altres crides l'envien a `Authorization: Bearer <token>`.
- Quan el token caduca, o davant d'un 401, l'aplicació demana un token nou amb `GET /user/login` i repeteix la crida una vegada. Si no pot, tanca la sessió.

## Crides

| Mètode i ruta | Ús |
|---|---|
| `POST /user/patient` | Registre de pacient |
| `POST /user/doctor` | Registre de metge |
| `POST /user/login` | Inici de sessió (`email`, `password`) |
| `GET /user/login` | Renovació del token |
| `GET /user` | Perfil de l'usuari |
| `GET /user/{email}` | Dades d'un pacient |
| `GET /user/doctor/patients/mine` | Pacients del metge |
| `GET /user/doctor/patients/search?q=&limit=` | Cerca de pacients |
| `POST /user/doctor/patients/assign` i `/unassign` | Afegir o desvincular pacients (`patients`: llista de correus) |
| `GET /report/{email}?timezone=` | Informe en PDF |
| `POST /qr` | Codi QR de l'informe |
| `GET /activity` | Catàleg d'activitats, amb filtres |
| `GET /activity/recommended` | Activitat recomanada |
| `POST /activity/complete` | Resultat d'una activitat |
| `GET /question/daily` i `/question/diary` | Pregunta del dia i del diari |
| `POST /transcription/chunk` i `/complete` | Enviament de l'àudio per fragments |
| `GET /llm-recommendation` | Tasca recomanada |

## Llista de pacients

L'aplicació demana `GET /user/doctor/patients/mine?include=activity`. Si un pacient arriba amb el camp `activity`, el fa servir. Si arriba sense, demana les dades d'aquell pacient amb `GET /user/{email}?graphs=false`, una a una. L'aplicació llegeix la resposta tant si porta gràfics com si no, de manera que funciona amb les dues respostes.

## Registre

### Pacient

```json
{
  "name": "Clara",
  "surname": "Puig",
  "email": "clara.puig@example.com",
  "password": "ClaraSegura1",
  "gender": "female",
  "age": 28,
  "height_cm": 168.5,
  "weight_kg": 64.3,
  "ailments": "Asma",
  "treatments": "Inhalador diari"
}
```

### Metge

```json
{
  "name": "Joan",
  "surname": "García",
  "email": "joan.garcia@example.com",
  "password": "DrGarcia123",
  "gender": "male"
}
```

El formulari no envia `doctors` ni `patients`: els pacients s'afegeixen després des de la llista del metge.

### Validacions del formulari

- Nom i cognoms: obligatoris.
- Email: format vàlid.
- Contrasenya: 8 caràcters o més, amb majúscula, minúscula i número.
- Sexe: `male` o `female`.
- Pacient: edat de 0 a 120, alçada de 50 a 250 cm, pes de 20 a 350 kg, diagnòstic i tractament obligatoris.

### Resposta (201)

```json
{
  "email": "clara.puig@example.com",
  "name": "Clara",
  "surname": "Puig",
  "access_token": "...",
  "role": {
    "ailments": "Asma",
    "gender": "female",
    "age": 28,
    "treatments": "Inhalador diari",
    "height_cm": 168.5,
    "weight_kg": 64.3,
    "doctors": []
  }
}
```

## Errors

- L'aplicació mostra el `message` (o els `errors` d'un 422) del servidor. Si hi falta o conté detalls tècnics, i sempre amb un 500 o superior, mostra un text propi en català. A l'inici de sessió, els errors 400, 401 i 404 tenen sempre un text propi.
- Si no hi ha connexió, demana de comprovar-la i tornar-ho a provar.
