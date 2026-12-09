-- ============================================================
-- 可持续证据中台 · Supabase / Postgres 数据库草案 v0.1
-- 用法：Supabase Dashboard → SQL Editor → 粘贴执行
-- 前提：已开启 Auth（Email 或手机号），Storage 已启用
-- ============================================================

create extension if not exists "pgcrypto";

-- ---------- 组织与成员 ----------
create table if not exists public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  org_name    text,
  role        text default 'brand' check (role in ('brand','factory','consultant','admin')),
  created_at  timestamptz not null default now()
);

alter table public.profiles enable row level security;
create policy "profiles_select_own" on public.profiles
  for select using (auth.uid() = id);
create policy "profiles_update_own" on public.profiles
  for update using (auth.uid() = id);
create policy "profiles_insert_own" on public.profiles
  for insert with check (auth.uid() = id);

-- ---------- 项目 ----------
create table if not exists public.projects (
  id          uuid primary key default gen_random_uuid(),
  owner       uuid not null references auth.users(id) on delete cascade,
  brand_name  text not null,
  category    text,
  sku         text,
  market      text,
  period      text,
  status      text not null default 'draft' check (status in ('draft','submitted','evaluated')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index if not exists idx_projects_owner on public.projects(owner);

alter table public.projects enable row level security;
create policy "projects_all_own" on public.projects
  for all using (auth.uid() = owner) with check (auth.uid() = owner);

-- ---------- 证据文件（对象存储里的元数据） ----------
create table if not exists public.evidence_files (
  id            uuid primary key default gen_random_uuid(),
  project_id    uuid not null references public.projects(id) on delete cascade,
  file_name     text not null,
  mime_type     text,
  size_bytes    bigint,
  storage_path  text not null,            -- bucket 内的路径
  sha256        text,                     -- 防篡改
  uploaded_by   uuid references auth.users(id),
  created_at    timestamptz not null default now()
);
create index if not exists idx_evidence_project on public.evidence_files(project_id);

alter table public.evidence_files enable row level security;
create policy "evidence_all_owner" on public.evidence_files
  for all using (
    exists (select 1 from public.projects p where p.id = project_id and p.owner = auth.uid())
  ) with check (
    exists (select 1 from public.projects p where p.id = project_id and p.owner = auth.uid())
  );

-- ---------- 认证 / 编号 ----------
create table if not exists public.certificates (
  id          uuid primary key default gen_random_uuid(),
  project_id  uuid not null references public.projects(id) on delete cascade,
  cert_type   text not null check (cert_type in ('gots','grs','rws','oeko_tex','zdhc','bluesign','epr')),
  cert_no     text,
  evidence_file uuid references public.evidence_files(id),
  verified    boolean not null default false,   -- 是否已核验
  verified_at timestamptz,
  verify_note text,
  created_at  timestamptz not null default now()
);

alter table public.certificates enable row level security;
create policy "cert_all_owner" on public.certificates
  for all using (
    exists (select 1 from public.projects p where p.id = project_id and p.owner = auth.uid())
  ) with check (
    exists (select 1 from public.projects p where p.id = project_id and p.owner = auth.uid())
  );

-- ---------- 运营数据（灵活字段用 jsonb） ----------
create table if not exists public.operational_data (
  id          uuid primary key default gen_random_uuid(),
  project_id  uuid not null references public.projects(id) on delete cascade,
  data        jsonb not null default '{}'::jsonb,
  -- 示例：{"fiber":"羊毛","origin":"中国新疆","process":"意大利织造",
  --        "energy_kwh_per_unit":8.5,"water_m3_per_unit":0.12,
  --        "wastewater":"bio","scrap":"recycle","unsold":"donate"}
  created_at  timestamptz not null default now()
);

alter table public.operational_data enable row level security;
create policy "ops_all_owner" on public.operational_data
  for all using (
    exists (select 1 from public.projects p where p.id = project_id and p.owner = auth.uid())
  ) with check (
    exists (select 1 from public.projects p where p.id = project_id and p.owner = auth.uid())
  );

-- ---------- 报告与评分 ----------
create table if not exists public.evaluations (
  id          uuid primary key default gen_random_uuid(),
  project_id  uuid not null references public.projects(id) on delete cascade,
  scores      jsonb not null,            -- {"compliance":74,"evidence":72,"fit":71,"overall":72}
  dims        jsonb not null,            -- 五维分{"material":3,...}
  regs        jsonb not null,            -- 法规状态 {"espr":"partial",...}
  runtime     jsonb not null,            -- 权重、证据折扣、模型版本
  created_by  uuid references auth.users(id),
  created_at  timestamptz not null default now()
);
create index if not exists idx_eval_project on public.evaluations(project_id);

alter table public.evaluations enable row level security;
create policy "eval_select_owner" on public.evaluations
  for select using (
    exists (select 1 from public.projects p where p.id = project_id and p.owner = auth.uid())
  );
-- 评分只允许服务端写（service_role 绕过 RLS）
create policy "eval_insert_owner" on public.evaluations
  for insert with check (
    exists (select 1 from public.projects p where p.id = project_id and p.owner = auth.uid())
  );

-- ---------- 审计日志 ----------
create table if not exists public.audit_logs (
  id          bigint generated always as identity primary key,
  project_id  uuid references public.projects(id) on delete cascade,
  actor       uuid references auth.users(id),
  action      text not null,            -- e.g. 'evidence.upload', 'evaluate.run'
  detail      jsonb default '{}'::jsonb,
  created_at  timestamptz not null default now()
);
create index if not exists idx_audit_project on public.audit_logs(project_id, created_at desc);

alter table public.audit_logs enable row level security;
create policy "audit_select_owner" on public.audit_logs
  for select using (
    project_id is null or exists (
      select 1 from public.projects p where p.id = project_id and p.owner = auth.uid()
    )
  );

-- ---------- 对象存储 ----------
-- 在 Storage 中新建 bucket：evidence（private）
insert into storage.buckets (id, name, public)
values ('evidence', 'evidence', false)
on conflict (id) do nothing;

create policy "evidence_upload_own" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'evidence'
    and (storage.foldername(name))[1] in (
      select id::text from public.projects where owner = auth.uid()
    )
  );

create policy "evidence_read_own" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'evidence'
    and (storage.foldername(name))[1] in (
      select id::text from public.projects where owner = auth.uid()
    )
  );

create policy "evidence_delete_own" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'evidence'
    and (storage.foldername(name))[1] in (
      select id::text from public.projects where owner = auth.uid()
    )
  );

-- ---------- 更新时间触发器 ----------
create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

drop trigger if exists trg_projects_touch on public.projects;
create trigger trg_projects_touch
  before update on public.projects
  for each row execute function public.touch_updated_at();
