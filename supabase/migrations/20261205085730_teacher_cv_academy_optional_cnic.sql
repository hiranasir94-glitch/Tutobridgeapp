-- Optional teacher CV (private: readable only by the teacher and admins, like the other verification fields).
alter table public.teacher_verification add column cv_doc_url text
  constraint teacher_verification_cv_doc_url_check check (cv_doc_url is null or cv_doc_url like id::text || '/%');

update storage.buckets set allowed_mime_types = array['image/jpeg','image/png','image/webp','application/pdf',
  'application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document']
where id = 'teacher_documents';

-- Academy registration: owner CNIC becomes optional; teacher count may be an exact number (older range values stay valid).
alter table public.academy_submissions alter column owner_cnic drop not null;
alter table public.academy_submissions drop constraint academy_submissions_teachers_count_check;
alter table public.academy_submissions add constraint academy_submissions_teachers_count_check
  check (teachers_count ~ '^[1-9][0-9]{0,2}$' or teachers_count in ('2-5','6-10','11-20','20+'));
