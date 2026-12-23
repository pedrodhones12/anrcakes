-- ANE Cakes Fair | Portal editorial de notícias
-- Cria estrutura isolada para o portal; não altera tabelas de outros módulos.

create table if not exists public.news_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.news_categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  description text,
  active boolean not null default true,
  display_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint news_categories_slug_format check (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$')
);

create table if not exists public.news (
  id uuid primary key default gen_random_uuid(),
  category_id uuid references public.news_categories(id) on delete set null,
  title text not null,
  slug text not null unique,
  excerpt text,
  content_blocks jsonb not null default '[]'::jsonb,
  cover_image_path text,
  cover_image_alt text,
  author_name text not null default 'ANE Cakes Fair',
  status text not null default 'draft'
    check (status in ('draft', 'published', 'archived')),
  featured boolean not null default false,
  published_at timestamptz,
  seo_title text,
  seo_description text,
  seo_image_path text,
  created_by uuid references auth.users(id) on delete set null,
  updated_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint news_slug_format check (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$'),
  constraint news_content_blocks_array check (jsonb_typeof(content_blocks) = 'array')
);

create table if not exists public.news_assets (
  id uuid primary key default gen_random_uuid(),
  news_id uuid references public.news(id) on delete cascade,
  storage_path text not null unique,
  placement text not null default 'inline'
    check (placement in ('cover', 'inline', 'gallery', 'social')),
  alt_text text,
  caption text,
  credit text,
  display_order integer not null default 0,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists news_publication_idx
  on public.news(status, published_at desc);
create index if not exists news_category_idx
  on public.news(category_id);
create index if not exists news_featured_idx
  on public.news(featured, published_at desc)
  where status = 'published';
create index if not exists news_assets_news_order_idx
  on public.news_assets(news_id, display_order);

create or replace function public.set_news_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists news_set_updated_at on public.news;
create trigger news_set_updated_at
before update on public.news
for each row execute function public.set_news_updated_at();

drop trigger if exists news_categories_set_updated_at on public.news_categories;
create trigger news_categories_set_updated_at
before update on public.news_categories
for each row execute function public.set_news_updated_at();

alter table public.news_admins enable row level security;
alter table public.news_categories enable row level security;
alter table public.news enable row level security;
alter table public.news_assets enable row level security;

drop policy if exists "news admins can read own membership" on public.news_admins;
create policy "news admins can read own membership"
on public.news_admins for select to authenticated
using (user_id = (select auth.uid()));

drop policy if exists "public can read active news categories" on public.news_categories;
create policy "public can read active news categories"
on public.news_categories for select to anon, authenticated
using (active = true);

drop policy if exists "news admins manage categories" on public.news_categories;
create policy "news admins manage categories"
on public.news_categories for all to authenticated
using (exists (
  select 1 from public.news_admins a where a.user_id = (select auth.uid())
))
with check (exists (
  select 1 from public.news_admins a where a.user_id = (select auth.uid())
));

drop policy if exists "public can read published news" on public.news;
create policy "public can read published news"
on public.news for select to anon, authenticated
using (
  status = 'published'
  and published_at is not null
  and published_at <= now()
);

drop policy if exists "news admins can read all news" on public.news;
create policy "news admins can read all news"
on public.news for select to authenticated
using (exists (
  select 1 from public.news_admins a where a.user_id = (select auth.uid())
));

drop policy if exists "news admins create news" on public.news;
create policy "news admins create news"
on public.news for insert to authenticated
with check (exists (
  select 1 from public.news_admins a where a.user_id = (select auth.uid())
));

drop policy if exists "news admins update news" on public.news;
create policy "news admins update news"
on public.news for update to authenticated
using (exists (
  select 1 from public.news_admins a where a.user_id = (select auth.uid())
))
with check (exists (
  select 1 from public.news_admins a where a.user_id = (select auth.uid())
));

drop policy if exists "news admins delete news" on public.news;
create policy "news admins delete news"
on public.news for delete to authenticated
using (exists (
  select 1 from public.news_admins a where a.user_id = (select auth.uid())
));

drop policy if exists "public can read assets for published news" on public.news_assets;
create policy "public can read assets for published news"
on public.news_assets for select to anon, authenticated
using (
  news_id is not null and exists (
    select 1 from public.news n
    where n.id = news_id
      and n.status = 'published'
      and n.published_at is not null
      and n.published_at <= now()
  )
);

drop policy if exists "news admins can read all assets" on public.news_assets;
create policy "news admins can read all assets"
on public.news_assets for select to authenticated
using (exists (
  select 1 from public.news_admins a where a.user_id = (select auth.uid())
));

drop policy if exists "news admins create assets" on public.news_assets;
create policy "news admins create assets"
on public.news_assets for insert to authenticated
with check (exists (
  select 1 from public.news_admins a where a.user_id = (select auth.uid())
));

drop policy if exists "news admins update assets" on public.news_assets;
create policy "news admins update assets"
on public.news_assets for update to authenticated
using (exists (
  select 1 from public.news_admins a where a.user_id = (select auth.uid())
))
with check (exists (
  select 1 from public.news_admins a where a.user_id = (select auth.uid())
));

drop policy if exists "news admins delete assets" on public.news_assets;
create policy "news admins delete assets"
on public.news_assets for delete to authenticated
using (exists (
  select 1 from public.news_admins a where a.user_id = (select auth.uid())
));

-- Explicit Data API grants: new projects may not expose new public tables by default.
grant select on public.news, public.news_categories, public.news_assets to anon, authenticated;
grant insert, update, delete on public.news, public.news_categories, public.news_assets to authenticated;
grant select on public.news_admins to authenticated;

-- Public bucket for article covers and inline editorial images.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'news-images',
  'news-images',
  true,
  10485760,
  array['image/jpeg', 'image/png', 'image/webp', 'image/avif']
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "public can view news images" on storage.objects;
create policy "public can view news images"
on storage.objects for select to anon, authenticated
using (bucket_id = 'news-images');

drop policy if exists "news admins upload images" on storage.objects;
create policy "news admins upload images"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'news-images'
  and exists (select 1 from public.news_admins a where a.user_id = (select auth.uid()))
);

drop policy if exists "news admins update images" on storage.objects;
create policy "news admins update images"
on storage.objects for update to authenticated
using (
  bucket_id = 'news-images'
  and exists (select 1 from public.news_admins a where a.user_id = (select auth.uid()))
)
with check (
  bucket_id = 'news-images'
  and exists (select 1 from public.news_admins a where a.user_id = (select auth.uid()))
);

drop policy if exists "news admins delete images" on storage.objects;
create policy "news admins delete images"
on storage.objects for delete to authenticated
using (
  bucket_id = 'news-images'
  and exists (select 1 from public.news_admins a where a.user_id = (select auth.uid()))
);

-- Starter categories; safe to re-run.
insert into public.news_categories (name, slug, description, display_order)
values
  ('Notícias', 'noticias', 'Novidades e comunicados da ANE Cakes Fair.', 1),
  ('Palestrantes', 'palestrantes', 'Anúncios e conteúdos sobre palestrantes.', 2),
  ('Programação', 'programacao', 'Programação, atividades e experiências do evento.', 3),
  ('Empreendedorismo', 'empreendedorismo', 'Histórias, negócios e oportunidades.', 4),
  ('Cultura', 'cultura', 'Cultura, território e iniciativas criativas.', 5),
  ('Bastidores', 'bastidores', 'Preparativos e bastidores da feira.', 6)
on conflict (slug) do nothing;
