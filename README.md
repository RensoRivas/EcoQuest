# EcoQuest

**Reciclaje, educación ambiental y participación ciudadana en Cusco, Perú.**

Proyecto académico y de portafolio desarrollado con Flutter y Dart. Integra autenticación con Supabase y reúne mapas de ecopuntos, guía de reciclaje, solicitudes de recolección, EcoPuntos, recompensas y perfil en una interfaz común para ciudadanos y administradores.

**Autor:** Renso Abel Rivas Miranda · [RensoRivas](https://github.com/RensoRivas)  
**Universidad:** Universidad Continental  
**Carrera:** Ingeniería de Sistemas e Informática  
**Curso:** Taller de Proyectos 2  
**Proyecto académico:** EcoQuest  
**Repositorio:** [github.com/RensoRivas/EcoQuest](https://github.com/RensoRivas/EcoQuest)

> **Estado:** Auth está implementado y probado con servicios simulados/HTTP interceptado; la aceptación completa con correos y sesiones reales en Android sigue pendiente. Los módulos de negocio conservan almacenamiento local. No es un servicio municipal operativo ni una aplicación certificada para producción.

> El banner provisional es una composición geométrica original de 272 × 110 píxeles, con [fuente reproducible](docs/publication/generate-original-banner.ps1) y [procedencia](assets/images/login_banner.provenance.json). El recurso anterior de Pinterest se conserva únicamente en almacenamiento local privado y no se distribuye. Véase [procedencia multimedia](docs/publication/MEDIA_REVIEW.md).

## Funcionalidades

| Módulo | Alcance actual |
|---|---|
| Autenticación | Login y registro Supabase, confirmación, invitación, recuperación, cambio de contraseña y cierre de sesión; sesión/PKCE en almacenamiento protegido |
| Roles | Perfil y rol consultados en PostgreSQL; el cliente no puede asignarse administración |
| Ecopuntos | Mapa OpenStreetMap, búsqueda/filtros, favoritos, detalle, fotografías y gestión por administrador |
| Guía de reciclaje | Cinco categorías, residuos admitidos y advertencias; contenido local disponible sin conexión |
| Recolección | Material, dirección/ubicación, calendario, horarios, cupos e historial de estados |
| EcoPuntos | Acreditación de actividades verificadas, saldo disponible e historial; controles contra duplicados en el repositorio local |
| Recompensas | Catálogo, stock, canjes e historial del prototipo local |
| Perfil | Datos de la sesión; nombre y fotografía locales; contraseña gestionada por Supabase Auth |

La base PostgreSQL incluye siete migraciones con RLS, grants explícitos y RPC transaccionales para cupos, acreditaciones y canjes. **Que esas RPC existan no significa que todos los repositorios Flutter ya las consuman:** esa migración de datos y operaciones permanece pendiente.

## Tecnologías

- **Flutter 3.50.1 / Dart 3.14.0**, versiones utilizadas en la validación. `pubspec.yaml` requiere Dart `^3.14.0`; `pubspec.lock` fija las dependencias resueltas.
- Material 3 mediante `material_ui`, con tema y componentes reutilizables.
- `supabase_flutter`, Supabase Auth, PostgreSQL y políticas RLS.
- `flutter_secure_storage` para sesión y PKCE; `shared_preferences` para JSON del prototipo local.
- `flutter_map`, `latlong2` y `geolocator` para mapa y ubicación solicitada por el usuario.
- `image_picker`, `path_provider`, `share_plus` y `url_launcher` para integración nativa.
- `flutter_test` e `integration_test`; HTTP interceptado en pruebas del SDK.
- Herramientas opcionales de auditoría SQL: Node.js, PostgreSQL local, Docker y Supabase CLI mediante npx.

Brevo se configura como SMTP de Supabase; sus credenciales no forman parte de Flutter ni son necesarias para compilar el proyecto.

## Arquitectura

Organización modular por responsabilidad, con inyección de servicios mediante `AppServices`/`AppScope` y notificaciones de estado con `ChangeNotifier`.

```text
lib/
  core/        Validaciones y utilidades
  models/      Entidades y modelos de dominio
  routes/      Rutas y controles de acceso de pantalla
  screens/     Pantallas de los módulos
  services/    Sesión Auth, adaptador Supabase, repositorios y servicios nativos
  theme/       Colores, tipografía y tema
  widgets/     Componentes y formularios reutilizables
test/          Pruebas unitarias y de widgets; fixtures sin acceso Cloud
integration_test/  Pruebas de dispositivo del prototipo
supabase/
  migrations/  Siete migraciones SQL canónicas
  audit/       Arnés SQL y documentación de auditorías
  deploy/      Consultas de inspección y planes de despliegue controlado
  storage/     Contrato de configuración de buckets
docs/          Informes técnicos, validaciones y preparación de publicación
assets/        Recursos gráficos utilizados por la aplicación
```

```mermaid
flowchart LR
    UI[Pantallas y componentes] --> Services[AppServices y AppScope]
    Services --> Session[SupabaseSession]
    Session --> Backend[Supabase Auth y perfil/roles PostgreSQL]
    Session --> Secure[Almacenamiento protegido del dispositivo]
    Services --> Repositories[Repositorios de negocio locales]
    Repositories --> Local[JSON y fotografías del dispositivo]
    Services --> Maps[OpenStreetMap y ubicación bajo demanda]
```

El nombre histórico `PrototypeSession` se mantiene únicamente como contrato abstracto para los repositorios. Las cuentas ficticias están en `test/support`; no son credenciales válidas para iniciar sesión en producción.

## Instalación

### Requisitos

- Flutter compatible con Dart 3.14 y Git.
- SDK Android y dispositivo/emulador para ejecutar la aplicación Android. La compilación verificada es **debug**.
- Conexión para descargar dependencias y utilizar Supabase o mapas en línea.
- En Windows, modo de desarrollador habilitado si Flutter necesita crear enlaces simbólicos para plugins.

Las carpetas iOS, web y escritorio contienen scaffolding Flutter; no se declara cerrada su aceptación, ni sus callbacks Auth, por la compilación Android.

### Obtener y verificar el código

Una vez publicado el contenido autorizado:

```sh
git clone https://github.com/RensoRivas/EcoQuest.git ecoquest
cd ecoquest
flutter doctor
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Las pruebas de `test/` no necesitan cuentas reales ni credenciales privadas. No ejecutan registros ni cambios de contraseña en Cloud.

APK debug esperado: `build/app/outputs/flutter-apk/app-debug.apk`. No se incluyen APK, cachés o dependencias descargadas en el repositorio.

### Configurar Auth para ejecutar

```sh
cp .env.example .env
```

En PowerShell: `Copy-Item .env.example .env`. Editar `.env` con la **clave publicable** del proyecto Supabase autorizado y ejecutar:

```sh
flutter devices
flutter run -d ID_ANDROID --dart-define-from-file=.env
```

`.env` está ignorado. Flutter no lo carga por sí solo: debe pasarse con `--dart-define-from-file`. No introducir contraseñas DB, service_role, claves secretas, tokens CLI ni credenciales Brevo en este archivo de configuración móvil.

**La URL está fijada actualmente en `lib/services/auth_config.dart`.** Para utilizar un Supabase propio, actualizar esa constante y usar la clave publicable del mismo proyecto. No existe una variable SUPABASE_URL implementada. La configuración incluida identifica el backend del titular: no efectuar escrituras en él sin autorización. Para demostraciones abiertas conviene un backend dedicado.

Consultar [configuración pública y backend propio](docs/publication/CONFIGURACION_PUBLICA.md) para el orden de migraciones, buckets y límites actuales de portabilidad. Clonar no ejecuta migraciones ni crea usuarios automáticamente.

### Confirmación, invitaciones y recuperación

El retorno Android es `ecoquest://auth-callback`; debe estar autorizado en Supabase Auth. Un enlace de correo debe abrirse manualmente en el Android con la aplicación instalada. Las invitaciones y recuperaciones conducen al formulario de contraseña. Los flujos PKCE iniciados en la aplicación deben completarse en el dispositivo correspondiente.

Guía de comprobación: [aceptación Android](docs/auth/PREPARACION_ACEPTACION_ANDROID.md). No compartir enlaces con tokens ni reutilizar automáticamente enlaces consumidos/caducados.

## Pruebas y evidencia

La última validación de la implementación registró **202 pruebas Flutter únicas aprobadas**, cero fallidas y cero omitidas; `flutter analyze` sin observaciones y APK debug generado. Incluye 46 casos específicos de Auth con backend simulado, HTTP interceptado y widgets. Es evidencia de esa revisión, no una garantía de que todos los flujos Cloud hayan sido aceptados con usuarios reales.

La verificación de publicación con el banner original de reemplazo se registra en [RELEASE_VERIFICATION.md](docs/publication/RELEASE_VERIFICATION.md).

- [Informe de Auth y límites comprobados](docs/auth/INFORME_INTEGRACION_AUTH.md).
- [Resumen estructurado de las 202 pruebas](docs/auth/evidence/RESULTADOS.json).
- [Despliegue SQL y resultados reales](supabase/deploy/INFORME_DESPLIEGUE_CLOUD.md).
- [Auditoría de privilegios](supabase/deploy/INFORME_FINAL_PRIVILEGIOS.md).
- [Auditoría PostgreSQL local opcional](supabase/audit/README.md), específica de Windows.
- [Preparación para repositorio público](docs/publication/INFORME_PUBLICACION.md).

Los informes históricos registran distintas etapas del proyecto. Algunos enlazan logs, configuraciones privadas o workdirs conservados localmente que **no se distribuyen**; sus resúmenes técnicos y fuentes de pruebas permanecen disponibles. Los tests nativos de `integration_test/` requieren un dispositivo y una preparación propia; no equivalen a pruebas de Auth real en Cloud.

## Datos, mapas y límites del prototipo

- Ecopuntos, guía, solicitudes, recompensas y edición local de perfil todavía no se sincronizan entre dispositivos. Los datos de ejemplo se presentan como demostrativos.
- Las solicitudes y fotos pueden contener información personal del dispositivo. No copiar preferencias, bases locales, capturas o respaldos a un repositorio público.
- La educación ambiental local puede consultarse sin Internet; Supabase y las teselas de OpenStreetMap requieren conectividad. No se ofrece descarga masiva de mapas ni disponibilidad garantizada del proveedor.
- La ubicación se solicita por acción del usuario, sin seguimiento de fondo.
- La validación final de correos reales, invitaciones, recuperación, reautenticación y persistencia nativa en Android sigue pendiente. No se habilitan administradores desde el formulario de registro.

## Seguridad, autoría y licencias

Consultar [SECURITY.md](SECURITY.md). Una clave publicable no es secreta ni sustituye RLS; las claves secretas nunca pertenecen al cliente.

Los mapas utilizan OpenStreetMap con atribución. Referencias: [copyright](https://www.openstreetmap.org/copyright) y [política de teselas](https://operations.osmfoundation.org/policies/tiles/). Los recursos de recompensas incluyen [procedencia registrada](assets/images/rewards/provenance.json).

El autor mantiene el proyecto **sin licencia explícita**, por decisión actual. No se añade un archivo LICENSE ni se concede una licencia general sobre el código. Los recursos de terceros conservan sus condiciones y avisos propios. El banner anterior sin licencia conocida no se distribuye; los detalles constan en el informe multimedia.

Repositorio oficial: https://github.com/RensoRivas/EcoQuest
