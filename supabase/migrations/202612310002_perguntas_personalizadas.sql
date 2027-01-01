-- Perguntas personalizadas da pesquisa Ane Cakes Fair
create table if not exists public.ane_survey_questions (
 id uuid primary key default gen_random_uuid(),
 title text not null check (length(trim(title)) > 2),
 section text not null default 'Perguntas adicionais',
 question_type text not null check (question_type in ('text','radio','checks','rating')),
 options text[] not null default '{}',
 sort_order integer not null default 1,
 active boolean not null default true,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint question_options_required check (
   (question_type in ('radio','checks') and cardinality(options)>0)
   or question_type in ('text','rating')
 )
);
alter table public.ane_survey_questions enable row level security;
drop policy if exists "public reads active survey questions" on public.ane_survey_questions;
create policy "public reads active survey questions" on public.ane_survey_questions
 for select to anon, authenticated using(active or public.is_ane_survey_admin());
drop policy if exists "admins manage survey questions" on public.ane_survey_questions;
create policy "admins manage survey questions" on public.ane_survey_questions
 for all to authenticated using(public.is_ane_survey_admin()) with check(public.is_ane_survey_admin());
grant select on public.ane_survey_questions to anon, authenticated;
grant insert,update,delete on public.ane_survey_questions to authenticated;
