# Auditoría ejecutable de migraciones

Este arnés inicia **PostgreSQL 17.7 real** en Windows, con directorio nuevo y puerto libre ligado solo a `127.0.0.1`. No se conecta a Supabase remoto ni reutiliza servidores, bases o directorios de datos existentes. Al terminar detiene exclusivamente su proceso y conserva sus datos/logs. No ejecuta `db reset` ni elimina clústeres.

Las herramientas Node pertenecen solamente a `supabase/audit/package.json` y su lockfile; no son dependencias de Flutter. Los binarios se obtuvieron mediante `embedded-postgres` / `@embedded-postgres/windows-x64`, con integridad fijada por npm. La contraseña de cada clúster se genera aleatoriamente y solo sirve al servidor local de prueba; no se incluye en Flutter ni en los informes.

## Ejecutar en Windows con Node

Desde `E:\EcoQuest\ecoquest`:

```powershell
npm.cmd ci --prefix supabase/audit --no-audit --no-fund
node supabase/audit/run.mjs
```

`run.mjs --original` utiliza el respaldo local `original_migrations/` para reproducir los defectos anteriores; se espera que falle. Ese respaldo no se incluye en el repositorio público: la opción histórica requiere disponer de la copia privada original. El modo normal usa las siete migraciones canónicas publicadas y no requiere ese respaldo. Las primeras pruebas del arnés incompleto se conservaron en los logs v1/v2 y no deben confundirse con la batería válida v4 de las migraciones originales.

`probe.mjs` solo comprueba aplicación/compilación de las siete migraciones. `run.mjs` agrega casos funcionales y concurrentes. Los fallos del producto y los del arnés se registran por separado en el informe.

## Alcance real y límites

- Es un motor PostgreSQL nativo, no un parser ni un emulador SQL.
- Roles, RLS, triggers, constraints, transacciones y bloqueos se ejecutan realmente.
- `auth.users`, `auth.uid()`, `auth.jwt()`, `storage.buckets` y `storage.objects` son **fixtures de compatibilidad mínimos**, creados únicamente en este clúster nuevo. No son los servicios GoTrue, PostgREST ni Storage de Supabase.
- Las pruebas usan conexiones independientes con `SET LOCAL ROLE authenticated/anon` y claims SQL de prueba. No verifican la firma criptográfica de JWT ni los flujos HTTP.
- Los buckets se preparan con metadata SQL **solo en el fixture**. No se propone hacerlo así en Supabase; allí deben crearse por API/Dashboard antes de 006.
- Las ocho pruebas concurrentes comprueban en `pg_stat_activity` que ambos clientes estén esperando un bloqueo antes de liberarlo. No equivalen a dos llamadas secuenciales.
- La inyección de fallos crea/quita restricciones propias de prueba en el clúster aislado. No altera restricciones de ninguna instalación real.
- No hay archivos binarios de Storage ni comprobación de sus límites/URLs firmadas. Esos seis escenarios de integración aparecen en `pending.json`.

Resultados: `logs/final-*.json`; informe: `INFORME_AUDITORIA.md`. No declarar preparación para producción basándose solamente en esta batería.
