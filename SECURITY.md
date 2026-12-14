# Seguridad de EcoQuest

EcoQuest es una entrega académica con integración Auth y módulos de negocio todavía locales. No se presenta como un servicio público de recolección ni como un sistema validado de extremo a extremo en producción.

- Las claves publicables de Supabase identifican la aplicación; la autorización depende de RLS, grants y comprobaciones del servidor. No equivalen a una contraseña de administrador.
- Nunca incluir claves secretas, service_role, tokens CLI, contraseñas DB/SMTP o material de firma en Flutter, commits, incidencias, capturas o logs públicos.
- Los correos de invitación/recuperación contienen enlaces de un solo uso o temporales: no adjuntarlos a incidencias. Proporcionar únicamente el mensaje de error saneado.
- No probar flujos que escriban en el Supabase del titular sin autorización. Usar un backend propio y datos ficticios para investigar problemas.
- Los archivos `private/`, respaldos y clústeres locales se conservan fuera de la publicación mediante `.gitignore`. Eso no elimina secretos que ya estuvieran en un historial Git anterior.

Si se descubre una exposición real, avisar al responsable por un canal privado y revocar/rotar la credencial afectada antes de valorar una corrección del historial. No publicar el valor en un issue. El canal de contacto del repositorio deberá concretarse antes de su publicación.

Referencias: [claves de Supabase](https://supabase.com/docs/guides/getting-started/api-keys), [gestión de datos sensibles en GitHub](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/removing-sensitive-data-from-a-repository).
