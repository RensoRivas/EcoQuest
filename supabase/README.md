# EcoQuest · Propuesta de migración a Supabase

> Estado actualizado: las migraciones fueron validadas localmente y aplicadas al proyecto del titular. Véanse el [informe de despliegue](deploy/INFORME_DESPLIEGUE_CLOUD.md), el [cierre de privilegios](deploy/INFORME_FINAL_PRIVILEGIOS.md) y el [README principal](../README.md). El texto siguiente se conserva como documento histórico; sus pendientes iniciales no describen el estado actual. No ejecutar sus comandos contra el proyecto del titular desde un clon público.

**Estado: no desplegado en Supabase remoto. Se ejecutó y corrigió el SQL en PostgreSQL local aislado; falta validación con el stack completo de Supabase.**

Consultar primero el [informe de auditoría posterior](audit/INFORME_AUDITORIA.md), sus resultados reales y pendientes.

- [Informe: entidades, seguridad, transacciones y migración local](INFORME_MIGRACION.md).
- [Scripts SQL ordenados](migrations/): 7 migraciones, 34 tablas (31 de dominio y 3 internas), 4 vistas y 15 RPC de aplicación.
- [Configuración propuesta de buckets privados](storage/buckets.json).
- [Consultas posteriores de comprobación, no ejecutadas](review/post_deploy_checks.sql).
- [Plan de pruebas de aceptación, pendiente de ejecución](review/acceptance_plan.md).
- [Comprobación estática y conservación del código fuente](review/static_review.json).

No se modificaron Flutter, sus dependencias, diseño, Gradle, NDK ni Android. No se conectó el proyecto remoto ni se solicitaron sus credenciales. Las herramientas de prueba se aislaron en `supabase/audit`; el SQL solo se ejecutó en clústeres nuevos de auditoría. Tampoco se modificó ATARAXIA.

## Orden propuesto, únicamente después de la revisión

| Archivo | Responsabilidad |
|---|---|
| `20261213000100_domain.sql` | Esquemas, tipos, tablas, claves, índices, RLS cerrado inicialmente |
| `20261213000200_integrity_and_auth.sql` | Alta desde Auth, comprobación de roles y reglas de integridad |
| `20261213000300_transactional_api.sql` | Reservas, validación, canjes, entrega, stock y disponibilidad |
| `20261213000400_content_and_photos_api.sql` | Edición atómica, revisiones y ciclo de vida de fotos |
| `20261213000500_rls_and_read_models.sql` | Permisos explícitos, políticas y vistas con RLS del invocante |
| `20261213000600_storage.sql` | Verificación de buckets y políticas de Storage |
| `20261213000700_reference_data.sql` | Catálogos y contenido educativo inicial, sin datos de usuarios |

Antes de **006**, los buckets deben crearse mediante Storage API o Dashboard conforme a `storage/buckets.json`. El SQL no escribe metadatos de archivos ni crea buckets directamente. Si hay políticas previas de Storage o buckets incompatibles, **006 se detiene** para revisión; no elimina políticas ajenas.

Son migraciones de una sola aplicación, para esquemas nuevos y con un mismo propietario de base de datos confiable. No son scripts de sincronización ni de importación automática. No ejecutar `db push`, `db reset` ni copiar estas consultas al proyecto productivo en esta etapa.

Solo después de validar todo se propondrá exponer `ecoquest` en Data API. `ecoquest_private` debe permanecer fuera de los esquemas expuestos. Este cambio del Dashboard tampoco se realizó.
