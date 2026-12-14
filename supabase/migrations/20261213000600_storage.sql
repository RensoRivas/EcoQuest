-- DRAFT. Dedicated private buckets. No deletion from storage.objects with SQL.
begin;
-- Permissive policies combine with OR. Refuse to assume old broad policies are safe.
do $preflight$
begin
  if not exists (select 1 from pg_catalog.pg_class c join pg_catalog.pg_namespace n on n.oid=c.relnamespace
    where n.nspname='storage' and c.relname='objects' and c.relrowsecurity) then
    raise exception 'Supabase storage.objects with RLS enabled is required';
  end if;
  if exists (select 1 from pg_catalog.pg_policies where schemaname='storage' and tablename='objects') then
    raise exception 'Existing Storage policies require manual review before adding EcoQuest policies; do not drop them blindly';
  end if;
  if (select count(*) from storage.buckets b where b.id in ('ecoquest-avatars','ecoquest-ecopoints','ecoquest-rewards')
    and b.public=false and b.file_size_limit=5242880
    and b.allowed_mime_types @> array['image/jpeg','image/png','image/webp']::text[]
    and b.allowed_mime_types <@ array['image/jpeg','image/png','image/webp']::text[]) <> 3 then
    raise exception 'Create/configure the three private buckets through Storage API/Dashboard using supabase/storage/buckets.json before migration 006';
  end if;
end $preflight$;

create policy ecoquest_photo_upload on storage.objects for insert to authenticated
  with check (bucket_id in ('ecoquest-avatars','ecoquest-ecopoints','ecoquest-rewards')
    and ecoquest_private.can_upload_photo(bucket_id,name));
create policy ecoquest_photo_read on storage.objects for select to authenticated
  using (bucket_id in ('ecoquest-avatars','ecoquest-ecopoints','ecoquest-rewards')
    and ecoquest_private.can_read_photo(bucket_id,name));
create policy ecoquest_retired_photo_delete on storage.objects for delete to authenticated
  using (bucket_id in ('ecoquest-avatars','ecoquest-ecopoints','ecoquest-rewards')
    and ecoquest_private.can_delete_photo(bucket_id,name));
-- Deliberately NO UPDATE policy: upload with upsert=false and a new UUID path.
-- File deletion must go through Storage API after retire_photo, never SQL DELETE.
-- Existing grants/ownership of Supabase-managed storage tables are not changed.
commit;
