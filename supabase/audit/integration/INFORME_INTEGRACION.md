# Validación integral de Supabase local — EcoQuest

Fecha: 13 de diciembre de 2026 (America/Lima). Proyecto exclusivo: `E:\EcoQuest\ecoquest`.

## Dictamen

Las siete migraciones están preparadas para un despliegue remoto controlado, sujeto a configurar allí los buckets, exposición de esquemas, Auth y primer administrador. Esta conclusión valida la base de datos y sus API; no implica que Flutter ya esté integrado con Supabase ni autoriza una ejecución remota. No se conectó a Supabase Cloud.

## Resultados ejecutados

| Batería final | Ejecutadas | Aprobadas | Fallidas | Pendientes |
|---|---:|---:|---:|---:|
| Integración real Docker/Auth/REST/RPC/Storage/HTTP | 28 | 28 | 0 | 0 |
| Regresión SQL PostgreSQL nativo | 65 | 65 | 0 | 0 |
| Total de casos de las baterías finales | 93 | 93 | 0 | 0 |

Los seis escenarios pendientes del informe anterior quedaron cubiertos por los 28 casos de integración; no se suman nuevamente como seis pruebas adicionales. La primera ejecución HTTP de 22 casos también aprobó, pero se excluye del total para no contar dos veces los casos repetidos. Las comprobaciones de inventario y hashes se registran por separado y tampoco inflan el total.

Evidencias reproducibles y detalladas:

- [28 casos HTTP, tiempos y aserciones](evidence/http-1797187546578.json), [salida completa](evidence/http-console-2.log).
- [65 casos de regresión](../logs/final-1797187560528.json), [salida completa](evidence/sql-regression-console.log).
- [Inventario final, buckets y hashes](evidence/final-verification.json).
- [Historial real de migraciones y versión](evidence/schema-created.json), [creación API de buckets](evidence/bucket-creation.json).

## Entorno aislado y aplicación de migraciones

Se utilizó `npx.cmd --yes supabase@3.6.0`, Docker Engine 29.10.1 y un proyecto local independiente: `local-stack-64f6e86160`, bajo `supabase/audit/local-stack-64f6e86160`. PostgreSQL real del stack: 17.12 Linux; Auth GoTrue v2.199.0; PostgREST v16.7; Storage v1.106.5; Mailpit v1.31.3. Los nueve contenedores del stack permanecen en ejecución; todos los que ofrecen healthcheck estaban saludables al cierre y REST respondió a las pruebas.

API: `http://127.0.0.1:55421`. Studio: `http://127.0.0.1:55423`. Base de datos local: puerto 55422. Los scripts rechazan endpoints que no sean loopback. No se ejecutaron login, link, push, reset ni comandos remotos. El entorno y sus datos de prueba se conservan.

Se aplicaron primero las migraciones 001–005 usando `migration up --workdir`, se crearon los tres buckets mediante Storage API y se aplicaron 006–007 con el mismo comando. El historial de Supabase contiene exactamente las siete versiones esperadas. Las copias ejecutadas coinciden por SHA-256 con los originales.

### Incidencia encontrada y corregida

El arranque inicial exponía `ecoquest` a PostgREST antes de existir el esquema. Falló la caché con SQLSTATE 3F000 y la comprobación de salud de CLI. Se corrigió la secuencia: arrancar exponiendo `public,graphql_public`, aplicar el DDL y después exponer `ecoquest`, recargando la configuración y caché de PostgREST. Nunca se expuso `ecoquest_private`. La CLI retiró automáticamente el primer stack vacío tras fallar su arranque; todavía no se habían creado datos de aplicación. El segundo arranque y las pruebas completas finalizaron correctamente.

No se encontraron errores nuevos que exigieran modificar las siete migraciones. Se conservaron las correcciones SQL de la auditoría anterior y se repitieron sus regresiones. Los registros de arranque y aplicación que pueden contener claves locales permanecen en la carpeta privada ignorada, sin reproducir sus valores en este informe.

## Seis escenarios completados

1. **Instalación completa.** Historial de siete migraciones; 31 tablas de dominio y tres privadas; cuatro vistas; 38 funciones. Cero tablas propias sin RLS. Inventario: 39 políticas en los esquemas propios y Storage, y 37 triggers no internos en los esquemas propios, Auth y Storage. Las comprobaciones posdespliegue ejecutaron sus consultas y las ocho consultas de invariantes no encontraron infracciones.
2. **Auth real.** Signup, correo de confirmación capturado por Mailpit local, bloqueo de login previo a confirmación, confirmación, login con contraseña, JWT aceptado por REST, contraseña incorrecta rechazada, refresh y cierre de sesión con refresh revocado. Se verificaron administrador y ciudadanos; la promoción inicial del administrador fue realizada por el operador SQL local, no mediante metadatos controlados por el cliente. Un usuario previo a las migraciones quedó correctamente incorporado por el backfill. Los metadatos de rol y saldo falsificados no conceden privilegios.
3. **REST y RPC.** Creación y lectura de solicitudes, aislamiento entre usuarios, educación ambiental editable solo por administrador, cinco categorías disponibles, validación de recolección, saldo y canjes. Se rechazaron modificaciones ciudadanas de rol, estados administrativos, acreditaciones y stock, JWT alterados y acceso al esquema privado. Revocar el rol de administrador invalidó sus RPC administrativas aun conservando un JWT firmado vigente.
4. **Fotos reales.** Subidas binarias JPEG a los tres buckets: avatar, ecopunto y recompensa. Se compararon hashes del contenido descargado. Storage rechazó archivos superiores a 5 MiB y MIME no permitido.
5. **Permisos de fotos.** Aislamiento entre propietarios de avatares; lectura y firma ajenas rechazadas; sobrescritura bloqueada; rutas públicas rechazadas para buckets privados; URL firmada válida y posteriormente caducada. Fotos de catálogo/ecopunto accesibles al ciudadano después de su publicación. Una foto referenciada no pudo retirarse ni eliminarse; tras desvincularla y retirarla se eliminó solo ese objeto nuevo de prueba. No se eliminaron fotos ni datos preexistentes.
6. **Concurrencia HTTP.** Seis casos lanzaron peticiones simultáneas y comprobaron al menos dos sesiones bloqueadas antes de liberar el bloqueo de control: último cupo, reintento idéntico de reserva, acreditación concurrente, último stock, canje idéntico y gasto concurrente del saldo. Se conservaron cupos, un solo crédito/débito por operación, stock no negativo y saldo no negativo. Además, un proxy local descartó realmente la respuesta después del commit de un canje: el reintento recuperó el mismo resultado sin otro débito.

## Alcance y límites reales

- Las 28 pruebas usaron servicios Auth, REST y Storage reales del stack Docker. Las 65 regresiones SQL usaron otro clúster PostgreSQL 17.7 Windows aislado con fixtures de compatibilidad de Auth/Storage: no se presentan como 65 pruebas de API real. Esta separación evita insertar metadatos simulados de Storage en el stack de blobs reales.
- Para comprobar la finalización de recolecciones sin esperar al calendario, se prepararon algunas solicitudes/fechas históricas mediante el operador SQL local. La transición administrativa y acreditación se ejecutaron por RPC HTTP. No se afirma haber esperado una recolección física.
- El correo fue capturado localmente; no se verificó SMTP de producción. No se probaron límites Free, infraestructura Cloud, backups remotos ni recuperación de desastres. No se realizó una importación de datos reales del prototipo.
- El cierre de sesión invalida el refresh token probado. No se afirma revocación instantánea de JWT de acceso ya emitidos antes de su caducidad; los permisos administrativos se consultan en la base de datos y sí respondieron al cambio de rol.
- No se modificaron Flutter, interfaces, Android, Gradle, NDK ni ATARAXIA. Los 99 archivos de código/configuración protegidos por la captura de esta ejecución conservan sus hashes. Las siete migraciones también permanecen idénticas. La diferencia histórica del archivo generado de plugins respecto a una captura anterior no se revirtió ni se atribuye a esta ejecución.
- Cero casos pendientes dentro de estas dos baterías. La configuración e implantación remota y la futura integración Flutter quedan fuera del alcance ejecutado.

## Orden exacto para el futuro despliegue

Con revisión y autorización del entorno de destino, mantener este orden:

1. `20261213000100_domain.sql`
2. `20261213000200_integrity_and_auth.sql`
3. `20261213000300_transactional_api.sql`
4. `20261213000400_content_and_photos_api.sql`
5. `20261213000500_rls_and_read_models.sql`
6. Crear mediante Storage los buckets **privados** `ecoquest-avatars`, `ecoquest-ecopoints` y `ecoquest-rewards`: 5 242 880 bytes; MIME `image/jpeg`, `image/png`, `image/webp`. Después aplicar `20261213000600_storage.sql`.
7. `20261213000700_reference_data.sql`

Exponer `ecoquest` en Data API después de existir; nunca `ecoquest_private`. Mantener deshabilitada la exposición automática de nuevas tablas. Configurar confirmación de correo, URLs y SMTP de destino; asignar el primer administrador a un UUID Auth verificado mediante una operación de operador, nunca con una clave privada incluida en Flutter. Ejecutar de nuevo las comprobaciones posdespliegue. En un destino con datos se requiere además revisar previamente colisiones, respaldos y el plan de importación; las pruebas locales no sustituyen esa revisión.

## Archivos y conservación

Nuevos scripts: `configure.mjs`, `local.mjs`, `prepare.mjs`, `expose.mjs`, `run-http.mjs`, `collect.mjs`, dentro de esta carpeta, junto con configuración/estado local y evidencias. `.gitignore` de la auditoría excluye el stack generado y `integration/private/`. `pending.json` se actualiza con los seis resultados, conservando su versión anterior en `evidence/pending-before.json`. El informe anterior conserva su contenido histórico y enlaza esta actualización.

Credenciales y contraseñas locales solo se emplean en el entorno de auditoría; no se publican en las evidencias ni se incorporan a Flutter. No se eliminaron migraciones, respaldos ni datos previos. Los registros de prueba y volúmenes permanecen conservados.
