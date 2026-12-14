create table if not exists public.programacao_limpeza (
    id uuid primary key default gen_random_uuid(),
    created_at timestamptz not null default timezone('utc'::text, now()),
    data_programada date not null,
    turno text not null,
    instalacao text,
    atividade text not null,
    ciclo text,
    lider_responsavel text,
    codigo_ciclo text,
    unidade text,
    area_local text,
    descricao_atividade text,
    localizacao_ativo text,
    frequencia integer,
    criticidade text,
    ute text,
    tipo text,
    cenario text,
    mo_planejada integer,
    mo_real integer,
    media_por_operacao numeric,
    status text not null default 'Pendente'
        check (status in ('Pendente', 'Em Andamento', 'Concluído', 'Bloqueado')),
    inicio_real timestamptz,
    fim_real timestamptz,
    observacao text,
    fotos_antes text[] not null default '{}',
    fotos_depois text[] not null default '{}'
);

-- Migracao segura caso a tabela anterior ja tenha sido criada.
alter table public.programacao_limpeza
    add column if not exists codigo_ciclo text,
    add column if not exists unidade text,
    add column if not exists area_local text,
    add column if not exists descricao_atividade text,
    add column if not exists localizacao_ativo text,
    add column if not exists frequencia integer,
    add column if not exists criticidade text,
    add column if not exists ute text,
    add column if not exists tipo text,
    add column if not exists cenario text,
    add column if not exists mo_planejada integer,
    add column if not exists mo_real integer,
    add column if not exists media_por_operacao numeric,
    add column if not exists fotos_antes text[] not null default '{}',
    add column if not exists fotos_depois text[] not null default '{}';

do $$
begin
    if not exists (
        select 1
        from pg_constraint
        where conname = 'chk_mo_valores'
          and conrelid = 'public.programacao_limpeza'::regclass
    ) then
        alter table public.programacao_limpeza
            add constraint chk_mo_valores
            check (coalesce(mo_planejada, 0) >= 0 and coalesce(mo_real, 0) >= 0);
    end if;
end $$;

create or replace function public.atualizar_media_mo()
returns trigger
language plpgsql
as $$
begin
    if new.mo_real is not null then
        new.media_por_operacao = new.mo_real;
    elsif tg_op = 'UPDATE' then
        new.media_por_operacao = null;
    end if;
    return new;
end;
$$;

drop trigger if exists trg_atualizar_media_mo on public.programacao_limpeza;
create trigger trg_atualizar_media_mo
before insert or update of mo_real
on public.programacao_limpeza
for each row execute function public.atualizar_media_mo();

update public.programacao_limpeza
set
    codigo_ciclo = coalesce(codigo_ciclo, ciclo),
    unidade = coalesce(unidade, instalacao),
    area_local = coalesce(area_local, instalacao),
    descricao_atividade = coalesce(descricao_atividade, atividade),
    localizacao_ativo = coalesce(localizacao_ativo, instalacao),
    cenario = coalesce(cenario, 'SEM PRODUÇÃO')
where
    codigo_ciclo is null
    or unidade is null
    or area_local is null
    or descricao_atividade is null
    or localizacao_ativo is null
    or cenario is null;

create index if not exists idx_programacao_limpeza_data
    on public.programacao_limpeza (data_programada);
create index if not exists idx_programacao_limpeza_lider
    on public.programacao_limpeza (lider_responsavel);
create index if not exists idx_programacao_limpeza_status
    on public.programacao_limpeza (status);

alter table public.programacao_limpeza enable row level security;

-- Implantacao: acesso publico pela anon key.
-- Para restringir depois, remova estas policies e substitua por policies
-- vinculadas a auth.uid(), roles ou claims de login.
drop policy if exists "Leitura anonima de programacao" on public.programacao_limpeza;
create policy "Leitura anonima de programacao"
on public.programacao_limpeza for select
to anon, authenticated
using (true);

drop policy if exists "Inclusao anonima de programacao" on public.programacao_limpeza;
create policy "Inclusao anonima de programacao"
on public.programacao_limpeza for insert
to anon, authenticated
with check (true);

drop policy if exists "Atualizacao anonima de programacao" on public.programacao_limpeza;
create policy "Atualizacao anonima de programacao"
on public.programacao_limpeza for update
to anon, authenticated
using (true)
with check (true);

drop policy if exists "Exclusao anonima de programacao" on public.programacao_limpeza;
create policy "Exclusao anonima de programacao"
on public.programacao_limpeza for delete
to anon, authenticated
using (true);

do $$
begin
    if not exists (
        select 1
        from pg_publication_tables
        where pubname = 'supabase_realtime'
          and schemaname = 'public'
          and tablename = 'programacao_limpeza'
    ) then
        alter publication supabase_realtime add table public.programacao_limpeza;
    end if;
end $$;

insert into storage.buckets (id, name, public)
values ('limpeza-fotos', 'limpeza-fotos', true)
on conflict (id) do update set public = true;

drop policy if exists "Fotos de limpeza publicas" on storage.objects;
create policy "Fotos de limpeza publicas"
on storage.objects for select
to anon, authenticated
using (bucket_id = 'limpeza-fotos');

drop policy if exists "Insercao publica de fotos de limpeza" on storage.objects;
create policy "Insercao publica de fotos de limpeza"
on storage.objects for insert
to anon, authenticated
with check (bucket_id = 'limpeza-fotos');

drop policy if exists "Atualizacao publica de fotos de limpeza" on storage.objects;
create policy "Atualizacao publica de fotos de limpeza"
on storage.objects for update
to anon, authenticated
using (bucket_id = 'limpeza-fotos')
with check (bucket_id = 'limpeza-fotos');
