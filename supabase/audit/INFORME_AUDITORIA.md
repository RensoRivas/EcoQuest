> Actualizaci?n: las seis integraciones pendientes se ejecutaron y aprobaron. V?ase [informe de integraci?n local](integration/INFORME_INTEGRACION.md). El contenido siguiente se conserva como registro hist?rico.

# Auditoría de las siete migraciones SQL de EcoQuest

Proyecto: `E:\EcoQuest\ecoquest`. Fecha de referencia: 13 de diciembre de 2026, America/Lima.

**Dictamen: SQL validado y corregido en PostgreSQL local; todavía no listo para desplegarse en Supabase remoto.** Falta la validación del stack completo y sus API reales, detallada en seis escenarios pendientes. No se ejecutaron migraciones remotas ni se modificó Flutter.

## Resultados reales

| Ejecución | Resultado |
|---|---|
| Aplicación de migraciones 001–007 en PostgreSQL aislado | 7/7 aplicadas correctamente |
| Batería válida sobre scripts originales, antes de corregir | 52 casos: 50 aprobados, 2 fallidos |
| Batería final ampliada sobre scripts corregidos | **65 casos: 65 aprobados, 0 fallidos** |
| Concurrencia incluida en la batería final | 8 casos aprobados con dos conexiones bloqueadas simultáneamente en cada caso |
| Integración completa Supabase/HTTP | **6 escenarios pendientes; ninguno declarado aprobado** |
| Comparación con manifiesto histórico de Flutter/Android | 107 hashes coinciden; 1 archivo generado difiere, no editado por esta auditoría |
| Verificador estático de archivos | 16 controles correctos; 1 control de conservación detecta esa diferencia |

Los siete pasos de aplicación y las comprobaciones estáticas no se suman otra vez a los 65 casos funcionales. Tampoco se suman los reintentos de la batería. Los 49 escenarios del plan de diseño inicial no corresponden uno a uno con los tests implementados; el inventario actual y exacto es [test_results.json](test_results.json) y los pendientes son [pending.json](pending.json).

Evidencia principal: [summary.json](summary.json), [baseline-1797183521262.json](logs/baseline-1797183521262.json), [final-1797184011844.json](logs/final-1797184011844.json). El último archivo incluye cada caso, duración y prueba de bloqueo concurrente. También se conserva la primera ejecución final de 64 casos y el probe inicial de compilación.

## Entorno realmente utilizado

No se encontraron `supabase`, `docker` ni `psql` en PATH ni Docker Desktop/Supabase/PostgreSQL en las rutas habituales inspeccionadas. Disponibles: Node v24.12.0 y npm 11.6.2. Evidencia inicial: [tools.json](logs/tools.json).

Se descargaron herramientas de auditoría **solo dentro de `supabase/audit`**, con `package.json` y lockfile propios: `embedded-postgres` y `pg`. El binario ejecutado informó:

`PostgreSQL 17.7 on x86_64-windows, compiled by msvc-19.44.35219, 64-bit`.

Cada ejecución creó un clúster nuevo en `supabase/audit/clusters`, eligió un puerto libre ligado exclusivamente a `127.0.0.1`, generó su contraseña local y terminó deteniendo su propio servidor. Se conservaron los directorios de datos y logs; no se reutilizó ni borró una base existente. No se instaló un servicio global. El paquete proporciona binarios PostgreSQL nativos; no es un parser o emulador SQL. [Fuente de la herramienta](https://github.com/leinelissen/embedded-postgres).

**Límite fundamental:** se crearon fixtures mínimos para `auth.users`, `auth.uid()`, `auth.jwt()`, `storage.buckets` y `storage.objects`. Las pruebas usan roles PostgreSQL reales y claims SQL con `SET LOCAL ROLE`, pero no ejecutan GoTrue, PostgREST o Storage API, ni verifican firmas JWT o blobs. La compatibilidad con el SQL usado por Supabase está parcialmente comprobada; la compatibilidad con todos sus servicios/propietarios/configuración real sigue pendiente.

La versión PostgreSQL efectivamente probada es 17.7. El requisito de diseño >=15 no significa que se haya ejecutado esta batería en todas esas versiones.

## Hallazgos comprobados y correcciones

### 1. Nombre vacío en metadata bloqueaba el alta y podía bloquear el backfill

Un `full_name` compuesto por tabulaciones/saltos de línea no era vacío para el `btrim` inicial. El trigger posterior normalizaba el nombre a vacío y el CHECK de `profiles` rechazaba el INSERT. Se reprodujo con SQLSTATE `23514` en `AUTH02` sobre los scripts originales.

**Corrección en `20261213000200_integrity_and_auth.sql`:** nuevo helper interno `initial_display_name`, que acepta solo metadata de tipo string, colapsa espacios, recorta a 100 caracteres y utiliza `Ciudadano` cuando no hay un nombre válido. El alta y el backfill llaman al mismo helper. Se mantiene la prohibición de leer rol/saldo/estado desde metadata.

Regresiones finales aprobadas: `AUTH02`, `AUTH04` y `AUTH05`. `AUTH04` insertó una fila Auth con metadata problemática **antes** de aplicar las migraciones y confirmó que el backfill ahora funciona. Esto prueba el trigger/backfill SQL, no el registro HTTP de GoTrue.

### 2. Gamificación aceptaba tipos JSON incorrectos convirtiéndolos en texto

`admin_save_gamification` convertía un título numérico, por ejemplo `123`, a texto mediante `->>`, en vez de rechazar el payload incompatible con los modelos. La regresión `GUIDE03` esperaba rechazo y falló sobre los scripts originales porque la operación se aceptaba.

**Corrección en `20261213000400_content_and_photos_api.sql`:** se exige que cada paso/nivel sea un objeto, títulos/descripciones/nombres sean strings y umbrales sean números JSON enteros. Se mantienen los límites, umbral cero, unicidad y rollback transaccional.

Regresiones finales aprobadas: `GUIDE03` y `GUIDE04`; este último también guardó una configuración válida y comprobó rollback por umbrales duplicados/revisión obsoleta. Es un fallo de validación de datos, no una escalada de privilegios: el RPC ya exigía administrador.

Solo se modificaron esas dos migraciones. Las siete originales se respaldaron en `original_migrations` antes de editar; [summary.json](summary.json) contiene los hashes y la comparación. No hubo cambios funcionales en los otros cinco scripts.

Durante la construcción del arnés se corrigieron además una función JavaScript no marcada `async`, un parámetro de fecha sin cast y la serialización de arrays a JSON. Los logs iniciales/incompletos se conservaron; esos errores del arnés no se presentan como defectos de las migraciones ni se usan para el recuento final.

## Cobertura ejecutada

| Grupo | Casos aprobados | Comprobaciones principales |
|---|---:|---|
| AUTH | 5 | Trigger de alta, backfill, nombres inválidos/largos, rol ciudadano y cuenta inicial vacía |
| RLS | 8 | Aislamiento entre ciudadanos, administrador, suspensión, sesión anónima, columnas protegidas y revocación de rol |
| EC | 3 | Alta/edición atómica, al menos un material, revisión, favoritos y eliminación administrativa |
| GUIDE | 4 | Edición de educación/categorías/gamificación, tipos JSON, revisiones y rollback |
| COL | 9 | Alta pendiente, propietario, duplicados, snapshots, fechas, cupos, disponibilidad global y transiciones |
| PTS | 8 | Peso/fecha válidos, crédito único, tarifa cero, tarifa histórica, libro inmutable y rollback inducido |
| REW | 6 | Saldo/stock/precio/actividad, canje idempotente, edición obsoleta, entrega y rollback inducido |
| HIST | 1 | Vistas filtradas por propietario y pendientes/canceladas sin créditos ficticios |
| CON | 8 | Carreras reales de cupos, validación, gasto, stock, reintentos, solapamientos y retiro de foto |
| STO | 7 | Configuración de buckets y RLS/lifecycle de metadata SQL; sin afirmar carga binaria real |
| DB | 3 | RLS/vistas/privilegios, invariantes finales y consultas posteriores de auditoría |
| MIG | 2 | Importación legacy con actores desconocidos y mapeo estable entre lotes |
| TIME | 1 | Conversión explícita de hora Lima a instante UTC |
| **Total** | **65** | **0 fallidos** |

La aplicación completa de DDL verificó sintaxis de tablas, FK, UNIQUE, CHECK, índices GiST/B-tree, enums, columnas generadas, triggers, funciones y grants. El catálogo inspeccionado en este entorno registró **34 tablas, 68 índices, 176 restricciones y 39 políticas**, contando las políticas de Storage sobre el fixture. Se ejecutaron las 13 consultas de `review/post_deploy_checks.sql`; las ocho consultas de invariantes devolvieron cero filas. No se realizó un benchmark de rendimiento/volumen ni se afirma optimización de todos los planes.

Se comprobó mediante `pg_catalog` que todas las tablas propias tienen RLS, las cuatro vistas utilizan `security_invoker`, las funciones definer fijan un search_path vacío y `anon` no tiene EXECUTE sobre funciones propias. Las pruebas como ciudadano no pudieron escribir rol, estado, stock, libro de puntos ni actividades, ni ejecutar acciones administrativas. El administrador de aplicación tampoco puede editar roles directamente; esa operación sigue reservada al operador confiable.

Para concurrencia, cada caso abre conexiones independientes, mantiene un bloqueo desde una tercera conexión, espera a que `pg_stat_activity` muestre **dos clientes esperando un bloqueo**, y entonces los libera. Se comprobaron las respuestas y el estado final: un solo cupo/stock gastado, una sola acreditación/recibo, saldo no negativo y ausencia de referencia a foto retirada. No se sustituyó por llamadas secuenciales o una cola de JavaScript.

La inyección de errores creó restricciones exclusivamente de prueba en este clúster para hacer fallar el INSERT del crédito/débito. La transacción revirtió actividad/estado o recibo/stock/saldo completos; las restricciones de prueba se retiraron después. No se alteraron datos de EcoQuest ni restricciones de una base existente.

## Storage: qué se validó y qué no

Se comprobó la configuración propuesta de los tres buckets: `ecoquest-avatars`, `ecoquest-ecopoints`, `ecoquest-rewards`, privados, 5 MiB, JPEG/PNG/WebP. La migración 006 rechazó tanto políticas previas como configuración pública incompatible en pruebas aisladas.

Se ejecutaron realmente las políticas PostgreSQL de reserva/carga/lectura/retiro/borrado sobre filas de metadata. Se rechazaron rutas no reservadas, avatares ajenos, cargas de catálogo por ciudadanos, borrados de fotos referenciadas y sobrescrituras. Se permitió la lectura de catálogo publicado y de una foto conservada por un canje histórico. La carrera adjuntar/retirar conservó integridad.

**No se subió ningún archivo a un servidor Storage.** El límite de tamaño, el MIME del contenido binario, URLs públicas y URLs firmadas/expiración no se consideran aprobados por haber comparado columnas SQL. En Supabase real los buckets deben crearse por Storage API/Dashboard; las inserciones SQL de metadata pertenecen únicamente al fixture de pruebas. No se cambiaron los scripts para saltarse ese requisito.

## Seis escenarios pendientes

| ID | Pendiente |
|---|---|
| INT01 | Aplicar todo en stack Supabase local real: esquemas administrados, propietarios, roles, extensión y comportamiento de arranque |
| INT02 | Registro, confirmación de correo, login y JWT firmados de GoTrue |
| INT03 | Data API/PostgREST: esquema expuesto, privilegios de columna, vistas y RPC con JWT reales |
| INT04 | Creación de buckets y cargas binarias: privacidad, MIME y máximo de 5 MiB mediante Storage API |
| INT05 | Lifecycle de fotos por API y URLs públicas/firmadas, incluyendo expiración |
| INT06 | Concurrencia HTTP y pérdida/reintento de respuestas con los servicios reales |

No hay resultados inventados para estos casos. El SQL local aprobado no sustituye estos controles. Tampoco se importaron respaldos de usuarios reales: solo se probaron registros legacy sintéticos y sus restricciones.

## Herramientas faltantes y cómo instalarlas

Se necesitan **Docker Desktop** funcionando y **Supabase CLI** para completar INT01–INT06 en Windows. El runtime nativo experimental de Supabase no soporta Windows, por lo que no sustituye aquí a Docker. [Runtimes oficiales](https://supabase.com/docs/guides/local-development/docker-and-native-runtimes).

1. Instalar [Docker Desktop para Windows](https://docs.docker.com/desktop/setup/install/windows-install/) y habilitar/configurar el backend WSL 2 siguiendo su instalador y requisitos. Iniciar Docker Desktop y comprobar `docker version`.
2. Instalar la CLI como dependencia de la carpeta de auditoría, no globalmente ni en Flutter:

```powershell
Set-Location E:\EcoQuest\ecoquest
npm.cmd install --prefix supabase/audit --save-dev supabase
.\supabase\audit\node_modules\.bin\supabase.cmd --version
```

Con Node ya instalado, este método utiliza el runner/dependencia de proyecto documentado por Supabase. [Instalación oficial de CLI](https://supabase.com/docs/guides/local-development/cli/getting-started).

Crear entonces **otro directorio local nuevo y sin enlace remoto**, por ejemplo bajo `supabase/audit`, e iniciar allí un stack Supabase base sin copiar todavía estas siete migraciones. No usar `supabase link`, `login`, un `db push` remoto ni `db reset` sobre un proyecto existente. El stack vacío permite crear los buckets por API y aplicar el orden siguiente por pasos. No ejecutar automáticamente las siete en un reset si los buckets aún no existen: 006 está diseñada para detenerse.

Estas instalaciones globales del sistema/arranque completo no se realizaron. PostgreSQL temporal y cliente Node ya están disponibles en la carpeta de auditoría para repetir la batería SQL.

## Orden exacto de implementación propuesto

**Primero completar las seis pruebas pendientes en el entorno Supabase local aislado.** El orden de implementación revisado es:

1. `20261213000100_domain.sql`
2. `20261213000200_integrity_and_auth.sql`
3. `20261213000300_transactional_api.sql`
4. `20261213000400_content_and_photos_api.sql`
5. `20261213000500_rls_and_read_models.sql`
6. **Pausa operativa:** crear/configurar los tres buckets privados mediante Storage API o Dashboard, siguiendo `storage/buckets.json`. Revisar cualquier política Storage previa; no borrarla para forzar el preflight.
7. `20261213000600_storage.sql`
8. `20261213000700_reference_data.sql`
9. Ejecutar pruebas/consultas posteriores y revisar los grants. Solo después considerar exponer `ecoquest` en Data API; **nunca exponer `ecoquest_private`**. El primer administrador se asigna por operador a un UUID Auth verificado, no por metadata ni contraseña demo.

La pausa de buckets puede hacerse antes si ya están creados correctamente, pero debe completarse antes de 006. Los scripts son migraciones de una sola aplicación a esquemas nuevos: no se deben reejecutar sobre esquemas existentes ignorando errores.

## Diferencia detectada en un archivo generado

El último comparador detectó un hash distinto frente al manifiesto histórico para `android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java`. El resto de los 108 archivos, incluidos los Dart, pubspec y configuración Gradle, conserva su hash.

Se comprobó **sin escribir el archivo** que quitar únicamente el bloque de registro `IntegrationTestPlugin` de su contenido actual reproduce exactamente el SHA-256 histórico. Por tanto, la diferencia no es solo de saltos de línea. Su fecha de modificación registrada es 13/12/2026 12:44:59 en Lima; no se atribuye su origen a un proceso concreto. Esta auditoría no ejecutó Flutter ni editó ese archivo y no lo restauró ni cambió para hacer pasar el comparador.

La diferencia queda en [source_comparison.json](logs/source_comparison.json), y el control `flutter_and_android_unchanged` de `review/static_review.json` permanece en **false**. Las anteriores comunicaciones de coincidencia de los 108 hashes correspondían al control previo; la comprobación final es esta. No se presenta ese control como aprobado. Es una observación de integridad del archivo generado, separada de las 65 pruebas SQL aprobadas y de los seis escenarios de integración pendientes.

## Conservación y reproducción

- No se realizaron ediciones en interfaces, Dart, pubspec, Gradle, NDK, Android ni ATARAXIA. La comparación histórica tiene 107 coincidencias y la diferencia generada descrita arriba; no se ocultó ni revirtió.
- No se accedió al emulador ni se leyeron/modificaron sus preferencias o fotos.
- No se contactó al proyecto remoto ni se usaron sus claves/credenciales. Los únicos usuarios/contraseña utilizados son fixtures y una contraseña aleatoria del PostgreSQL local, fuera de Flutter.
- `original_migrations` conserva los scripts de entrada; `logs/` conserva resultados anteriores y finales. Los clústeres son nuevos, locales e ignorados por Git; no se ejecutó limpieza destructiva.
- Repetir con `npm.cmd ci --prefix supabase/audit --no-audit --no-fund` y `node supabase/audit/run.mjs`. Cada ejecución utiliza un directorio y puerto nuevos. Después, `node supabase/audit/collect_results.mjs` consolida las evidencias.

**Preparación final:** aptas para continuar con la validación Supabase local; **no certificar aún despliegue remoto/producción** hasta resolver INT01–INT06. Ninguna acción de despliegue remoto se efectuó o queda autorizada por este informe.
