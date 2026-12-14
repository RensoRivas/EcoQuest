# Despliegue controlado de EcoQuest en Supabase Cloud

> Actualización: la revisión de privilegios pendiente se cerró mediante consultas de solo lectura, sin discrepancias. Véase [informe final de privilegios](INFORME_FINAL_PRIVILEGIOS.md). Se conserva a continuación el registro histórico del despliegue.

Fecha: 13 de diciembre de 2026, America/Lima.

**Resultado: siete migraciones aplicadas, buckets creados y Data API configurada. Revisión final detenida por un error del procesador local de evidencias de permisos; no se declara validación completa.**

## Destino y autorización

Project Ref `stbdmqbhjwwzixivehdn`, proyecto y organización Ecoquest (`pdljuipbavsrgmaplpcc`), región `sa-east-1`, estado `ACTIVE_HEALTHY`. La CLI identificó explícitamente el destino como production. Se utilizó exclusivamente npx Supabase CLI 3.6.0 y el workdir preparado dentro de este proyecto. El titular autorizó el despliegue en esta conversación. No se trabajó sobre otro proyecto remoto.

## Inspección y respaldo previos

La nueva inspección confirmó el mismo estado observado anteriormente: cero usuarios Auth, cero buckets y archivos; sin esquemas `ecoquest`/`ecoquest_private`, sin tablas en `public` y sin `supabase_migrations.schema_migrations`. No se observaron colisiones. PostgreSQL remoto: 17.12 aarch64 Linux. Evidencia: [inventario previo](evidence/predeploy-inventory.json).

Se capturaron antes de las escrituras:

- DDL mediante `db dump --remote=<ref> --file ...`: `private/predeploy-20261213/ddl.sql` (3178 bytes).
- Configuración recuperable por CLI mediante `config pull` en otro workdir privado, más la previsualización sin cambios. Estos archivos pueden contener configuración sensible y no se publican.
- Estado de historial ausente, inventario de tablas/buckets y configuración de privilegios por defecto/event triggers mediante consultas de lectura. No se creó un historial para respaldarlo.

Los hashes y tamaños de respaldo se registraron en [resumen](evidence/deployment-summary.json). Se verificó existencia y contenido no vacío; **no se probó una restauración**. El dump estándar de CLI no constituye un respaldo completo de todos los esquemas internos gestionados por Supabase. No había usuarios ni objetos Storage que exportar. El respaldo de configuración incluye solo lo devuelto por la API/CLI; valores secretos enmascarados no son recuperables desde esa captura.

La configuración recuperada y el diff previo confirmaron `public, graphql_public` como esquemas de Data API. Los ACL por defecto de `postgres` carecían de SELECT/INSERT/UPDATE/DELETE automáticos para `anon`, `authenticated` y `service_role` en nuevas tablas de `public`. Los privilegios residuales TRUNCATE/REFERENCES/TRIGGER/MAINTAIN no equivalen a acceso CRUD por Data API. Los ACL propios de `supabase_admin` se inventariaron, sin alterarlos; no se usaron como si fueran permisos de creación del rol postgres. Referencia: [modelo de privilegios de Supabase](https://supabase.com/docs/guides/api/securing-your-api).

## Etapas aplicadas y verificadas

1. Aplicadas **001–005** con `migration up --remote=<ref> --yes`, estando presentes únicamente esas cinco copias verificadas. El historial se consultó antes de continuar: [evidencia](evidence/history-001-005.json).
2. Creación de buckets mediante `seed buckets --remote=<ref>` (Storage API). Se declararon solo los tres buckets autorizados, sin `objects_path` ni archivos para cargar. No se ejecutó un seed de datos SQL. [Verificación efectiva](evidence/buckets-created.json):

| Bucket | Público | Máximo | MIME |
|---|---|---:|---|
| ecoquest-avatars | No | 5242880 bytes | image/jpeg, image/png, image/webp |
| ecoquest-ecopoints | No | 5242880 bytes | image/jpeg, image/png, image/webp |
| ecoquest-rewards | No | 5242880 bytes | image/jpeg, image/png, image/webp |

3. Añadida la copia verificada de **006**, aplicada y comprobada en el [historial intermedio](evidence/history-006.json).
4. Añadida la copia verificada de **007** y aplicada. Únicamente catálogos, contenido y configuración de referencia de esa migración; no se importaron fixtures locales.
5. Data API actualizada mediante un **segundo workdir mínimo** `api-only/`: declara exclusivamente `api.schemas`. Se comprobó que el único cambio declarado fuera añadir `ecoquest`; luego se aplicó. A diferencia del config completo generado para el workdir, esta configuración mínima no declara Auth, SMTP, Storage ni ajustes de DB. La CLI 3.6.0 deja intactas las propiedades no declaradas. [Diff previo](evidence/api-only-diff.json), [resultado](evidence/api-only-apply.json), [diff posterior](evidence/api-after-diff.json).

Lista final: **public, graphql_public, ecoquest**. `ecoquest_private` no se añadió. La salida de aplicación indica una sola propiedad modificada, Auth y Storage sin cambios y once propiedades remotas no declaradas conservadas. No se publicó el config completo del workdir ni se cambió Auth/SMTP.

No se ejecutaron db push, db reset, reparación de historial, eliminación de objetos, promoción/creación de usuarios ni pruebas remotas con fixtures.

## Verificación posterior real

[Inventario y consultas originales de invariantes](evidence/post-deploy-inventory.json), [resumen de aserciones locales sobre esa evidencia](evidence/deployment-summary.json).

| Comprobación | Observado |
|---|---:|
| Migraciones en orden 001–007 | 7 |
| Tablas propias | 34 (31 de dominio y 3 privadas) |
| Tablas propias con RLS | 34 |
| Vistas con security_invoker y security_barrier | 4 |
| Funciones propias inventariadas con ACL/configuración | 38 |
| Políticas en esquemas propios y Storage | 39 |
| Triggers no internos en esquemas propios/Auth/Storage | 37 |
| Restricciones inventariadas | 176 |
| Índices inventariados | 68 |
| Buckets privados con límites/MIME correctos | 3 |
| Usuarios Auth | 0 |
| Archivos Storage | 0 |

Las **ocho consultas de invariantes** del archivo auditado `supabase/review/post_deploy_checks.sql` se ejecutaron incorporadas a una única consulta agregada, necesaria porque la CLI devuelve un solo resultset de archivos multisentencia. Todas devolvieron cero infracciones: saldo negativo, consistencia de recolecciones acreditadas, débito de canjes, sobreasignación de cupos, stock negativo, duplicados de operación, fotos ready sin objeto y buckets públicos. **8 aprobadas, 0 fallidas** en esta batería SQL de invariantes remotos. En una base todavía sin movimientos estas comprobaciones no sustituyen pruebas funcionales con usuarios.

El inventario también recuperó las definiciones de restricciones, índices, triggers, políticas y ACL/configuración de funciones. Sus cantidades no se presentan como pruebas independientes ni como una repetición de las 93 pruebas locales. El diff posterior no muestra cambios pendientes de propiedades declaradas de Data API. Los ACL por defecto de tablas permanecen exactamente iguales a la captura previa; no se habilitó la concesión automática CRUD a nuevas tablas creadas por postgres.

## Incidencia y parada solicitada

La consulta de inventario remoto terminó con código cero, pero `information_schema.role_table_grants` y `information_schema.column_privileges` devolvieron agregados null en esta sesión de consulta. El procesador local intentó aplicar `.filter()` al resultado null y lanzó `TypeError`. No es un error de migración ni demuestra que no existan grants: esas vistas pueden filtrar según la sesión y no se obtuvo evidencia suficiente para esa revisión.

Se comunicó el problema y se detuvieron las operaciones remotas, cumpliendo la instrucción de parar ante una fase fallida. Solo se procesaron después los archivos locales ya obtenidos y se generó este informe. El resumen local maneja por separado esa limitación y no aprueba permisos faltantes.

**Pendiente: una revisión final de privilegios de tablas y columnas**, preferiblemente con `pg_class.relacl`, `pg_attribute.attacl`, `pg_namespace.nspacl`, ACL efectivos de roles y contraste con los grants esperados de 005; sin escrituras. No se debe volver a ejecutar ninguna migración para corregir un problema del visor de evidencias. Tampoco se ha probado la API remota con cuentas, porque su creación está prohibida en este alcance.

Balance de resultados: 7 migraciones aplicadas correctamente; 8 invariantes SQL aprobadas; cero errores SQL remotos observados; **1 error de procesamiento local** y **1 revisión de permisos pendiente**. No se declara el despliegue íntegramente validado hasta cerrar esa revisión.

## Archivos y conservación

Las siete migraciones originales y sus copias ejecutadas conservan los hashes auditados. Los 99 archivos protegidos de Flutter/configuración Android de la captura previa permanecen idénticos. No se modificó ATARAXIA.

Archivos de esta ejecución bajo `supabase/deploy`: consultas `default_privileges.sql` y `post_deploy_inventory.sql`; configuración local de buckets en `cloud/supabase/config.jsonc`; workdir mínimo `api-only/supabase/config.jsonc`; script local `summarize-deployment.mjs`; este informe, evidencias y respaldos privados. El script de fases solo agregó copias 006 y 007 y verificó los siete hashes. Los logs de migración y creación están conservados en la carpeta privada ignorada. No se borraron respaldos ni evidencias anteriores. No se exponen contraseñas, tokens ni claves.

No hace falta una configuración manual de Data API para añadir `ecoquest`: ese cambio ya se aplicó y verificó. Auth, SMTP y el primer administrador continúan sin cambios, conforme a la restricción del titular.
