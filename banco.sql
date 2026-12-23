-- Painel Minuti. Execute apenas no projeto Supabase escolhido.
-- Não altera tabelas de outros sistemas. Não cria contas nem dados de exemplo.
begin;
create table public.minuti_painel_members (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('admin','viewer'))
);
create table public.minuti_painel_events (
  id uuid primary key default gen_random_uuid(),
  title text not null check (length(trim(title)) between 1 and 130),
  date date not null,
  start_time time(0) not null,
  end_time time(0),
  type text not null check (type in ('Reunião','Gravação','Visita','Entrega','Interno','Outro')),
  owner text not null default '' check (length(owner)<=100),
  location text not null default '' check (length(location)<=100),
  notes text not null default '' check (length(notes)<=500),
  check (end_time is null or end_time > start_time)
);
create table public.minuti_painel_notices (
  id uuid primary key default gen_random_uuid(),
  title text not null check (length(trim(title)) between 1 and 130),
  body text not null check (length(trim(body)) between 1 and 360),
  priority text not null default 'normal' check (priority in ('normal','attention','urgent')),
  starts_on date,
  ends_on date,
  author text not null default '' check (length(author)<=100),
  check (starts_on is null or ends_on is null or ends_on>=starts_on)
);
create index minuti_painel_events_date_idx on public.minuti_painel_events(date,start_time);
create index minuti_painel_notices_dates_idx on public.minuti_painel_notices(starts_on,ends_on);
alter table public.minuti_painel_members enable row level security;
alter table public.minuti_painel_events enable row level security;
alter table public.minuti_painel_notices enable row level security;
revoke all on public.minuti_painel_members,public.minuti_painel_events,public.minuti_painel_notices from public,anon,authenticated;
grant select on public.minuti_painel_members to authenticated;
grant select,insert,update,delete on public.minuti_painel_events,public.minuti_painel_notices to authenticated;

-- Cada usuário apenas consulta sua própria autorização. Não pode alterar o papel.
create policy minuti_member_self_read on public.minuti_painel_members
for select to authenticated using (user_id=(select auth.uid()));

-- Somente membros cadastrados podem consultar. A conta TV recebe apenas o dia atual.
create policy minuti_events_read on public.minuti_painel_events
for select to authenticated using (
  exists(select 1 from public.minuti_painel_members m
    where m.user_id=(select auth.uid()) and (
      m.role='admin' or (m.role='viewer' and date=(now() at time zone 'America/Sao_Paulo')::date)
    ))
);
create policy minuti_notices_read on public.minuti_painel_notices
for select to authenticated using (
  exists(select 1 from public.minuti_painel_members m
    where m.user_id=(select auth.uid()) and (
      m.role='admin' or (m.role='viewer'
        and (starts_on is null or starts_on<=(now() at time zone 'America/Sao_Paulo')::date)
        and (ends_on is null or ends_on>=(now() at time zone 'America/Sao_Paulo')::date))
    ))
);

create policy minuti_events_insert on public.minuti_painel_events
for insert to authenticated with check (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin'));
create policy minuti_events_update on public.minuti_painel_events
for update to authenticated using (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin'))
with check (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin'));
create policy minuti_events_delete on public.minuti_painel_events
for delete to authenticated using (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin'));
create policy minuti_notices_insert on public.minuti_painel_notices
for insert to authenticated with check (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin'));
create policy minuti_notices_update on public.minuti_painel_notices
for update to authenticated using (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin'))
with check (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin'));
create policy minuti_notices_delete on public.minuti_painel_notices
for delete to authenticated using (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin'));
-- Convites privados: somente contas com e-mail confirmado e previamente liberado
-- recebem automaticamente a autorização do painel.
create schema minuti_painel_private;
revoke all on schema minuti_painel_private from public,anon,authenticated;
create table minuti_painel_private.invites (
  email text primary key check (email=lower(email)),
  role text not null check (role in ('admin','viewer'))
);
revoke all on minuti_painel_private.invites from public,anon,authenticated;
create function minuti_painel_private.sync_member()
returns trigger language plpgsql security definer set search_path='' as $$
declare access_role text;
begin
  if new.email_confirmed_at is not null and new.email is not null then
    select i.role into access_role from minuti_painel_private.invites i where i.email=lower(new.email);
  end if;
  if access_role is not null then
    insert into public.minuti_painel_members(user_id,role) values(new.id,access_role)
      on conflict(user_id) do update set role=excluded.role;
  else
    delete from public.minuti_painel_members where user_id=new.id;
  end if;
  return new;
end;
$$;
revoke all on function minuti_painel_private.sync_member() from public,anon,authenticated;
create trigger minuti_painel_confirmed_email
after insert or update of email,email_confirmed_at on auth.users
for each row execute function minuti_painel_private.sync_member();
insert into minuti_painel_private.invites(email,role) values('admin@minutistudio.com','admin');
commit;

-- Para convidar uma conta TV antes de realizar o primeiro cadastro na tela de login:
-- insert into minuti_painel_private.invites(email,role) values('EMAIL_DA_TV','viewer');
-- Após criar usuários em Authentication > Users, configure seus papéis no SQL Editor:
-- insert into public.minuti_painel_members(user_id,role)
-- select id,'admin' from auth.users where email='EMAIL_ADMIN'
-- on conflict(user_id) do update set role=excluded.role;
-- insert into public.minuti_painel_members(user_id,role)
-- select id,'viewer' from auth.users where email='EMAIL_TV'
-- on conflict(user_id) do update set role=excluded.role;
