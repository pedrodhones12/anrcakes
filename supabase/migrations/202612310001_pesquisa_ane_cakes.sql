-- Pesquisa de satisfação Ane Cakes Fair
create extension if not exists pgcrypto;

create table if not exists public.ane_survey_participants (
 id uuid primary key default gen_random_uuid(),
 full_name text not null,
 age smallint not null check (age between 12 and 110),
 sex text not null,
 profession text not null,
 city text not null,
 state text,
 address text,
 cpf text,
 privacy_consent boolean not null default false,
 created_at timestamptz not null default now()
);
create table if not exists public.ane_survey_responses (
 id uuid primary key default gen_random_uuid(),
 participant_id uuid not null unique references public.ane_survey_participants(id) on delete cascade,
 answers jsonb not null,
 created_at timestamptz not null default now()
);
create table if not exists public.ane_survey_admins (
 user_id uuid primary key references auth.users(id) on delete cascade,
 created_at timestamptz not null default now()
);
alter table public.ane_survey_participants enable row level security;
alter table public.ane_survey_responses enable row level security;
alter table public.ane_survey_admins enable row level security;

create or replace function public.is_ane_survey_admin()
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.ane_survey_admins where user_id=auth.uid()); $$;

create or replace function public.submit_ane_survey(participant_data jsonb, answers_data jsonb)
returns uuid language plpgsql security definer set search_path=public
as $$
declare new_id uuid;
begin
 if coalesce((participant_data->>'privacy_consent')::boolean,false) is not true then
   raise exception 'Consentimento obrigatório.';
 end if;
 if length(trim(coalesce(participant_data->>'full_name',''))) < 2
    or length(trim(coalesce(participant_data->>'profession',''))) < 2
    or length(trim(coalesce(participant_data->>'city',''))) < 2
    or coalesce((participant_data->>'age')::int,0) not between 12 and 110 then
   raise exception 'Dados cadastrais inválidos.';
 end if;
 if participant_data ? 'cpf' and nullif(participant_data->>'cpf','') is not null
    and length(regexp_replace(participant_data->>'cpf','\\D','','g')) <> 11 then
   raise exception 'CPF inválido.';
 end if;
 insert into public.ane_survey_participants(full_name,age,sex,profession,city,state,address,cpf,privacy_consent)
 values(trim(participant_data->>'full_name'),(participant_data->>'age')::smallint,trim(participant_data->>'sex'),
 trim(participant_data->>'profession'),trim(participant_data->>'city'),nullif(trim(participant_data->>'state'),''),
 nullif(trim(participant_data->>'address'),''),nullif(regexp_replace(coalesce(participant_data->>'cpf',''),'\\D','','g'),''),true)
 returning id into new_id;
 insert into public.ane_survey_responses(participant_id,answers) values(new_id,coalesce(answers_data,'{}'::jsonb));
 return new_id;
end; $$;

revoke all on function public.submit_ane_survey(jsonb,jsonb) from public;
grant execute on function public.submit_ane_survey(jsonb,jsonb) to anon, authenticated;
grant select,insert,update,delete on public.ane_survey_admins to authenticated;
grant select,update,delete on public.ane_survey_participants to authenticated;
grant select,update,delete on public.ane_survey_responses to authenticated;

drop policy if exists "survey admins read participants" on public.ane_survey_participants;
create policy "survey admins read participants" on public.ane_survey_participants for select to authenticated using(public.is_ane_survey_admin());
drop policy if exists "survey admins update participants" on public.ane_survey_participants;
create policy "survey admins update participants" on public.ane_survey_participants for update to authenticated using(public.is_ane_survey_admin()) with check(public.is_ane_survey_admin());
drop policy if exists "survey admins delete participants" on public.ane_survey_participants;
create policy "survey admins delete participants" on public.ane_survey_participants for delete to authenticated using(public.is_ane_survey_admin());
drop policy if exists "survey admins read responses" on public.ane_survey_responses;
create policy "survey admins read responses" on public.ane_survey_responses for select to authenticated using(public.is_ane_survey_admin());
drop policy if exists "survey admins update responses" on public.ane_survey_responses;
create policy "survey admins update responses" on public.ane_survey_responses for update to authenticated using(public.is_ane_survey_admin()) with check(public.is_ane_survey_admin());
drop policy if exists "survey admins delete responses" on public.ane_survey_responses;
create policy "survey admins delete responses" on public.ane_survey_responses for delete to authenticated using(public.is_ane_survey_admin());
drop policy if exists "survey admins manage admins" on public.ane_survey_admins;
create policy "survey admins manage admins" on public.ane_survey_admins for all to authenticated using(public.is_ane_survey_admin()) with check(public.is_ane_survey_admin());

-- Depois de criar a conta de acesso no Supabase Authentication, execute:
-- insert into public.ane_survey_admins(user_id)
-- select id from auth.users where email = 'SEU_EMAIL_ADMIN';
