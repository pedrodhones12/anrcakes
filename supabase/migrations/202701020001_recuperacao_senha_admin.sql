-- Permite verificar se um Gmail pertence a um administrador autorizado
-- sem expor a lista de usuários administrativos.
create or replace function public.is_ane_survey_admin_email(email_to_check text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from auth.users u
    join public.ane_survey_admins a on a.user_id = u.id
    where lower(u.email) = lower(trim(email_to_check))
      and lower(u.email) like '%@gmail.com'
  );
$$;

revoke all on function public.is_ane_survey_admin_email(text) from public;
grant execute on function public.is_ane_survey_admin_email(text) to anon, authenticated;
