-- Storage bucket for teacher qualification/ID documents.
-- Objects are stored at path "<teacher_firebase_uid>/<filename>" so RLS can check
-- the first path segment against current_uid() (Firebase UID), since this project
-- doesn't use Supabase's native auth.users-based `owner` column.

insert into storage.buckets (id, name, public)
values ('teacher-documents', 'teacher-documents', false)
on conflict (id) do nothing;

drop policy if exists teacher_documents_storage_access on storage.objects;
create policy teacher_documents_storage_access on storage.objects
  for all using (
    bucket_id = 'teacher-documents'
    and (public.is_admin() or (storage.foldername(name))[1] = public.current_uid())
  )
  with check (
    bucket_id = 'teacher-documents'
    and (public.is_admin() or (storage.foldername(name))[1] = public.current_uid())
  );
