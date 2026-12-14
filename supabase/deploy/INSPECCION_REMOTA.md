# Inspección previa de Ecoquest Cloud

Fecha: 13 de diciembre de 2026 (America/Lima). Exclusivamente consultas de lectura; sin despliegue.

## Identidad verificada

Consultas reales: `projects list --output json` y `orgs list --output json`, mediante npx Supabase CLI 3.6.0.

| Propiedad | Resultado |
|---|---|
| Project Ref | `stbdmqbhjwwzixivehdn` |
| Nombre | Ecoquest |
| Organización | Ecoquest |
| ID de organización | `pdljuipbavsrgmaplpcc` |
| Región | `sa-east-1` — São Paulo |
| Estado | `ACTIVE_HEALTHY` |
| Destino indicado por CLI al consultar | production |
| PostgreSQL consultado | 17.12, aarch64 Linux |

El nombre, Ref, organización y región coinciden con los proporcionados por el titular. El plan Free fue informado por el titular; estos comandos no devolvieron información de facturación y no se presenta como verificación independiente.

Se vinculó únicamente `E:\EcoQuest\ecoquest\supabase\deploy\cloud` con `link --project-ref stbdmqbhjwwzixivehdn`. La vinculación guarda estado local; no aplica migraciones ni despliega el config local.

## Estado remoto observado

Evidencia: [resultado de inventario](evidence/remote-inventory.json), obtenido con `db query --remote=stbdmqbhjwwzixivehdn --read-only --file remote_inventory.sql`.

- No existen los esquemas `ecoquest` ni `ecoquest_private`.
- No hay tablas en `public` ni tablas propias de EcoQuest. Sí existen las tablas internas de Supabase: no se modificaron ni se interpretaron como datos del prototipo.
- No existe `supabase_migrations.schema_migrations`. No se creó para inspeccionarla. Las tablas internas `auth.schema_migrations`, `realtime.schema_migrations` y `storage.migrations` son historiales diferentes.
- Usuarios Auth: **0**.
- Buckets: **0**. Objetos Storage: **0**.
- Funciones propias de EcoQuest: **0**.
- Políticas en `public`, `ecoquest`, `ecoquest_private` y `storage`: **0**. El inventario confirma RLS en `storage.objects` y `storage.buckets`.
- No aparecieron ajustes de rol `pgrst.db_schemas` en el catálogo consultado. Esto **no determina** la configuración efectiva de esquemas expuestos del servicio Cloud. Debe comprobarse en Data API antes del despliegue; nunca exponer `ecoquest_private`.

No se observaron colisiones con las siete migraciones. La inspección es una fotografía del momento: repetirla antes de autorizar/ejecutar para detectar cambios concurrentes. No se alteran las tablas internas de Auth, Realtime, Vault ni Storage por diferencias de RLS respecto a las tablas propias de la aplicación.

## Ajuste del procedimiento de inspección

CLI 3.6.0 mostró un único conjunto de resultados al consultar el archivo multisentencia `preflight.sql`; esa salida por sí sola no permitía acreditar todos los inventarios. Se preparó `remote_inventory.sql`, que devuelve un único objeto agregado, y se ejecutó en modo de solo lectura. Su evidencia contiene los valores reales indicados arriba. No se modificó ninguna migración.

## Estado de autorización

**Detenido antes de cualquier modificación remota.** No se ejecutaron `migration up`, `db push`, `db reset`, seeds, reparación de historial, creación de buckets, cambios de Auth/API ni promoción de usuarios.

Se mantiene el [plan preparado](PLAN_DESPLIEGUE_CLOUD.md), con esta actualización de identidad e inventario. La nota de falta de sesión de ese documento describe el estado anterior y queda superada por esta inspección. Las siete migraciones originales conservan sus hashes; el workdir mantiene únicamente copias de 001–005.

Para autorizar el despliegue, el alcance concreto propuesto es:

1. Capturar respaldo de DDL/configuración/historial que corresponda y repetir preflight; detenerse ante datos nuevos o colisiones.
2. Aplicar 001–005 en el Ref verificado.
3. Crear los tres buckets privados con 5 242 880 bytes y MIME JPEG/PNG/WebP.
4. Aplicar 006 y después 007, comprobando el historial entre etapas.
5. Exponer `ecoquest` en Data API, mantener `ecoquest_private` excluido y preservar la exposición automática deshabilitada.
6. Ejecutar las comprobaciones SQL de lectura posteriores. Cualquier prueba remota que escriba necesita un alcance aprobado y no importará fixtures locales.

Auth y primer administrador siguen preparados pero requieren definir las URLs/SMTP aprobados y la identidad real del responsable. No se elegirá un correo ni se creará/promoverá una cuenta por inferencia. Esos cambios pueden autorizarse por separado cuando se concreten sus valores.

No se ha realizado todavía respaldo remoto completo ni verificado recuperación. No se afirma verificación de la configuración Cloud de Auth, SMTP, Data API o facturación mediante estas consultas SQL. No se transfirieron datos locales. Flutter, Android, ATARAXIA, respaldos y evidencias anteriores permanecen sin cambios.
