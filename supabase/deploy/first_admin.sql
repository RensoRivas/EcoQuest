-- NO EJECUTADO. Escritura remota que requiere autorización independiente.
-- Sustituir ambos valores tras verificar la identidad de un usuario REAL confirmado.
-- No crear usuarios de auditoría ni promover mediante user_metadata.
begin;
do $$
declare
  target_id uuid := '00000000-0000-0000-0000-000000000000';
  expected_email text := 'REEMPLAZAR_CORREO_REAL_CONFIRMADO';
begin
  lock table ecoquest.user_roles in share row exclusive mode;
  if target_id='00000000-0000-0000-0000-000000000000'::uuid
     or expected_email='REEMPLAZAR_CORREO_REAL_CONFIRMADO' then
    raise exception 'Configure explícitamente la identidad real aprobada';
  end if;
  if not exists (select 1 from auth.users where id=target_id
      and lower(email)=lower(expected_email) and email_confirmed_at is not null) then
    raise exception 'Usuario inexistente, correo diferente o sin confirmar';
  end if;
  if exists (select 1 from ecoquest.user_roles where role='admin' and user_id<>target_id) then
    raise exception 'Ya existe otro administrador: requiere revisión manual';
  end if;
  update ecoquest.user_roles set role='admin' where user_id=target_id;
  if not found then raise exception 'Falta perfil/rol provisionado por el trigger'; end if;
end $$;
commit;
