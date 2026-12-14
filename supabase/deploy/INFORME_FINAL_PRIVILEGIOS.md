# Revisión final de privilegios — EcoQuest Cloud

Fecha: 13 de diciembre de 2026, America/Lima. Project Ref exclusivo: `stbdmqbhjwwzixivehdn`, proyecto y organización Ecoquest.

**Dictamen: revisión pendiente cerrada, sin discrepancias de permisos encontradas. La base de datos está preparada para iniciar la configuración de autenticación real y la integración con Flutter.** Esta etapa no configura Auth ni prueba sesiones de usuarios remotos; no existen cuentas todavía.

## Operaciones realizadas y evidencia

Todas las operaciones remotas fueron de lectura: `db query --remote=<ref> --read-only` sobre catálogos y `config diff` para Data API. No se ejecutaron migraciones, escrituras, RPC de negocio, cambios de configuración, creación de usuarios ni pruebas que muten datos. La referencia de comparación fue consultada también en una transacción de solo lectura en el stack Docker ya auditado, sin generar fixtures nuevos.

- [Inventario remoto completo de ACL y permisos efectivos](evidence/privileges-remote.json).
- [Referencia local auditada](evidence/privileges-local-reference.json).
- [27 comprobaciones y resultados individuales](evidence/privileges-summary.json).
- [Consulta de configuración de Data API](evidence/privileges-api-config.json).
- [Resumen de despliegue reprocesado sin TypeError](evidence/deployment-summary-reprocessed.json).

## Resultados de esta ejecución

| Batería | Ejecutadas | Aprobadas | Fallidas | Pendientes |
|---|---:|---:|---:|---:|
| Revisión de privilegios sobre evidencias remotas/locales | 27 | 27 | 0 | 0 |
| Regresiones unitarias del procesador local | 6 | 6 | 0 | 0 |
| Total de esta ejecución | 33 | 33 | 0 | 0 |

Los 27 casos agrupan 4080 comprobaciones efectivas: seis de esquemas, 912 de tablas/vistas, 3048 de columnas y 114 de ejecución de funciones, además de contrastes de políticas, definiciones, roles, hashes y configuración. No se cuentan esas 4080 filas como pruebas independientes. Las 93 pruebas de la auditoría local y los ocho invariantes del despliegue son evidencia anterior; no se repitieron ni se suman a las 33 pruebas de este turno.

## Corrección del procesador

Se agregó `evidence-values.mjs`. El procesador distingue:

| Valor recibido | Interpretación |
|---|---|
| `undefined` | Evidencia ausente; insuficiente |
| `null` | Resultado nulo, no equivale a ausencia comprobada de grants |
| Tipo distinto de array | Formato inválido; insuficiente |
| `[]` | Resultado vacío; suficiente solo con una fuente de cobertura completa confirmada |
| Array con filas | Conserva las filas originales, aunque el filtro produzca cero coincidencias |

Ya no se ejecuta `.filter()` sobre null. Las seis regresiones se ejecutaron mediante `node --test supabase/deploy/evidence-values.test.mjs` y aprobaron. El resumen anterior se conserva sin sobrescribir; `summarize-deployment.mjs` genera una nueva evidencia reprocesada y reconoce el cierre posterior de ACL. Los null históricos de `information_schema` siguen marcados como insuficientes: no se transforman en permisos inexistentes ni resultados aprobados.

La consulta remota confirmó que `current_user` y `session_user` son `supabase_read_only_user`. Las vistas de privilegios de information_schema filtran según la sesión; no eran una fuente suficiente para inventariar todos los grants. La revisión usa los catálogos requeridos y funciones que comprueban el rol objetivo explícitamente.

## ACL, permisos efectivos y migración 005

Se consultaron `pg_class.relacl`, `pg_attribute.attacl`, `pg_namespace.nspacl`, `pg_proc.proacl`, `pg_auth_members`, atributos de `pg_roles`, `aclexplode`, `acldefault`, `pg_has_role` y las funciones `has_schema_privilege`, `has_table_privilege`, `has_column_privilege` y `has_function_privilege`.

Los ACL null se conservaron como valores brutos y se resolvieron con sus defaults donde corresponde; no se interpretan automáticamente como cero privilegios. Las comprobaciones efectivas incorporan permisos heredados y PUBLIC. Se comparó una matriz esperada derivada de los grants explícitos de la migración 005 y, adicionalmente, los resultados del stack local donde se aplicaron las siete migraciones verificadas. Ambas comparaciones coincidieron. La comparación normaliza el orden de claves JSON, sin descartar filas ni diferencias de permisos.

### anon

Sin USAGE ni CREATE en los esquemas propios; sin privilegios sobre tablas, vistas o columnas propias; sin EXECUTE sobre las 38 funciones propias. No es propietario, superusuario ni BYPASSRLS. Sin herencia adicional que conceda acceso.

### authenticated

USAGE en `ecoquest` y `ecoquest_private`, sin CREATE. SELECT sobre las tablas/vistas de `ecoquest`, sujeto a RLS y políticas de propietario/administrador/usuario activo según el objeto. Sin lectura o escritura de las tres tablas privadas.

Permisos directos de escritura exclusivamente previstos por 005:

| Objeto | Permiso | Restricción adicional |
|---|---|---|
| profiles | UPDATE de display_name, avatar_photo_id | Perfil propio y usuario activo |
| favorites | INSERT de user_id, ecopoint_id; DELETE | Propietario y usuario activo |
| ecopoints | DELETE | Administrador por RLS |
| collection_materials | UPDATE de points_per_kg, description | Administrador por RLS |
| reward_categories | INSERT/UPDATE de name | Administrador por RLS |

No se concedieron escrituras de tabla globales en los casos limitados a columnas. `profiles.status`, la identidad, rol y demás columnas protegidas no son editables por ese grant. Las políticas administrativas se contrastaron con sus expresiones reales y con la referencia auditada; que ciudadano y administrador compartan el rol SQL authenticated no concede al ciudadano los permisos administrativos de aplicación.

### service_role

Mantiene BYPASSRLS, como muestra su atributo real, pero no tiene USAGE/CREATE en los esquemas propios ni permisos efectivos sobre sus tablas, columnas o funciones. BYPASSRLS no sustituye grants de objetos ni de esquemas. Esto coincide con los revokes y grants actuales: **no se promete que un futuro proceso backend con service_role pueda operar sobre EcoQuest sin diseñar primero permisos explícitos apropiados**. No se otorgó ningún permiso adicional ni se utilizó una clave privada dentro de Flutter.

### PUBLIC, propiedad e herencia

Ningún grant a PUBLIC en esquemas propios, tablas/vistas, columnas o funciones. Ninguno de los tres roles de cliente es propietario de esos objetos ni tiene CREATE ROLE/CREATE DATABASE/superusuario. Las comprobaciones `pg_has_role` no encontraron roles adicionales heredados para anon, authenticated o service_role. El inventario completo de membresías se conserva en la evidencia.

## Protección de activos y estados

Los tres roles no tienen INSERT, UPDATE, DELETE ni otros privilegios de escritura efectivos de tabla/columna sobre:

- user_roles;
- point_accounts y point_entries;
- collection_activities;
- collection_requests y collection_status_events;
- rewards y reward_redemptions.

Por tanto, un cliente ciudadano no puede cambiar directamente roles, saldo/ledger, acreditaciones, stock ni estados de recolección o canje. Las operaciones autorizadas deben atravesar los RPC y sus validaciones transaccionales existentes. El perfil solo permite editar nombre y referencia de avatar con RLS de propietario.

No se intentaron escrituras remotas para probar los rechazos: la conclusión de esta etapa se basa en privilegios efectivos, definiciones y políticas reales, respaldada por las pruebas de escritura/rechazo ya realizadas previamente en local.

## RPC, esquema privado y RLS

- Quince RPC de `ecoquest` ejecutables por authenticated; anon y service_role no tienen EXECUTE. La lista coincide exactamente con 005, sin concesión global para funciones futuras.
- Cinco helpers privados ejecutables por authenticated: is_active_user, is_admin, can_upload_photo, can_read_photo y can_delete_photo. Los demás procedimientos privados —incluyendo actor, importación y triggers— no son invocables directamente por clientes.
- El USAGE de authenticated sobre `ecoquest_private` es intencional para esos helpers y políticas; no expone el esquema en Data API ni concede acceso a sus tablas.
- Las 38 definiciones de funciones coinciden con el stack auditado. Las SECURITY DEFINER fijan search_path vacío; las RPC administrativas y complete_collection usan actor(true), y la autorización consulta user_roles actual, no un rol administrativo controlado por metadatos del cliente.
- RLS habilitado en las 34 tablas propias. Las cuatro vistas conservan security_invoker y security_barrier.
- Las 39 políticas propias/Storage coinciden con el stack auditado. Los objetos protegidos solo tienen políticas SELECT para el cliente; las operaciones privilegiadas se realizan por las funciones revisadas.
- Storage mantiene las tres políticas acotadas a authenticated y sus helpers; no hay política UPDATE de objetos para permitir sobrescrituras.
- El diff remoto muestra sincronía con la lista declarada `public, graphql_public, ecoquest`; `ecoquest_private` permanece fuera de Data API. No se aplicó configuración.

## Discrepancias y limitaciones

**No se encontraron discrepancias reales de seguridad o grants respecto al diseño verificado.** No se propone ni se aplicó ninguna corrección SQL remota.

La base sigue sin usuarios Auth. No se verificaron login, SMTP, redirecciones ni peticiones REST/RPC con JWT de usuarios reales de Cloud; no pertenecen a esta revisión de solo lectura. Tampoco se comprobó restauración de backups. Las comprobaciones describen el estado observado; cambios administrativos posteriores requieren nueva revisión.

Las siete migraciones mantienen sus hashes y permanecen registradas una sola vez en orden. El reprocesado confirmó también los hashes de los 99 archivos protegidos y conservó las evidencias previas. No se modificaron Flutter, Android, Gradle, NDK ni ATARAXIA, ni se crearon usuarios o modificaron Auth/SMTP.

## Siguiente etapa

**Sí: la base está preparada para iniciar Auth real y la integración Flutter.** Primero deben concretarse y autorizarse URLs/redirecciones, correo/SMTP y la identidad del responsable inicial. Después se podrán crear cuentas reales y comprobar sesiones/roles/API de extremo a extremo, antes de dar por terminada la integración. El cierre actual valida los permisos de base de datos; no afirma que esa integración ya esté implementada.

Archivos nuevos: `privilege_inventory.sql`, `review-privileges.mjs`, `evidence-values.mjs`, `evidence-values.test.mjs`, este informe y sus evidencias. Se modificó únicamente el procesador local `summarize-deployment.mjs`; el informe de despliegue enlaza este cierre sin eliminar su registro histórico.
