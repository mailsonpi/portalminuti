-- Segunda migração: solicitações, sugestões e gestão de acessos.
begin;
alter table public.minuti_painel_members drop constraint minuti_painel_members_role_check;
alter table public.minuti_painel_members add constraint minuti_painel_members_role_check check (role in ('admin','employee','viewer'));

create table public.minuti_painel_access_invites (
 email text primary key check (email=lower(trim(email)) and length(email) between 3 and 254 and position('@' in email)>1),
 name text not null default '' check(length(name)<=120),
 role text not null check(role in ('admin','employee','viewer')),
 created_at timestamptz not null default now()
);
insert into public.minuti_painel_access_invites(email,role)
select email,role from minuti_painel_private.invites;
alter table public.minuti_painel_access_invites enable row level security;
revoke all on public.minuti_painel_access_invites from public,anon,authenticated;
grant select,insert,update,delete on public.minuti_painel_access_invites to authenticated;
create policy minuti_invites_read on public.minuti_painel_access_invites for select to authenticated
using (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin'));
create policy minuti_invites_insert on public.minuti_painel_access_invites for insert to authenticated
with check (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin') and email<>lower(coalesce((select auth.jwt())->>'email','')));
create policy minuti_invites_update on public.minuti_painel_access_invites for update to authenticated
using (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin') and email<>lower(coalesce((select auth.jwt())->>'email','')))
with check (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin') and email<>lower(coalesce((select auth.jwt())->>'email','')));
create policy minuti_invites_delete on public.minuti_painel_access_invites for delete to authenticated
using (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin') and email<>lower(coalesce((select auth.jwt())->>'email','')));

-- O convite é a fonte de autorização, mas somente e-mails confirmados recebem o papel.
create or replace function minuti_painel_private.sync_member()
returns trigger language plpgsql security definer set search_path='' as $$
declare access_role text;
begin
  if new.email_confirmed_at is not null and new.email is not null then
    select i.role into access_role from public.minuti_painel_access_invites i where i.email=lower(new.email);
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
create function minuti_painel_private.sync_invite()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='DELETE' or (tg_op='UPDATE' and old.email<>new.email) then
   delete from public.minuti_painel_members m using auth.users u where m.user_id=u.id and lower(u.email)=old.email;
 end if;
 if tg_op<>'DELETE' then
   insert into public.minuti_painel_members(user_id,role)
   select id,new.role from auth.users where lower(email)=new.email and email_confirmed_at is not null
   on conflict(user_id) do update set role=excluded.role;
 end if;
 if tg_op='DELETE' then return old; else return new; end if;
end;
$$;
revoke all on function minuti_painel_private.sync_invite() from public,anon,authenticated;
create trigger minuti_painel_invite_changes
after insert or update or delete on public.minuti_painel_access_invites
for each row execute function minuti_painel_private.sync_invite();

alter policy minuti_events_read on public.minuti_painel_events using (
exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and (m.role in ('admin','employee') or (m.role='viewer' and date=(now() at time zone 'America/Sao_Paulo')::date))));
alter policy minuti_notices_read on public.minuti_painel_notices using (
exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and (m.role in ('admin','employee') or (m.role='viewer' and (starts_on is null or starts_on<=(now() at time zone 'America/Sao_Paulo')::date) and (ends_on is null or ends_on>=(now() at time zone 'America/Sao_Paulo')::date)))));

create table public.minuti_painel_requests (
 id uuid primary key default gen_random_uuid(),
 client text not null check(length(trim(client)) between 1 and 120),
 title text not null check(length(trim(title)) between 1 and 130),
 body text not null check(length(trim(body)) between 1 and 1200),
 kind text not null check (kind in ('solicitacao','sugestao')),
 status text not null default 'pendente' check (status in ('pendente','andamento','resolvido')),
 priority text not null default 'normal' check (priority in ('normal','attention','urgent')),
 created_by uuid not null default auth.uid(),
 created_by_email text not null default coalesce(auth.jwt()->>'email',''),
 created_at timestamptz not null default now()
);
create index minuti_requests_created_by_idx on public.minuti_painel_requests(created_by);
create index minuti_requests_status_idx on public.minuti_painel_requests(status,created_at desc);
alter table public.minuti_painel_requests enable row level security;
revoke all on public.minuti_painel_requests from public,anon,authenticated;
grant select,insert,update,delete on public.minuti_painel_requests to authenticated;
create policy minuti_requests_read on public.minuti_painel_requests for select to authenticated
using (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role in ('admin','employee')));
create policy minuti_requests_insert on public.minuti_painel_requests for insert to authenticated
with check (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role in ('admin','employee')) and created_by=(select auth.uid()) and created_by_email=coalesce((select auth.jwt())->>'email',''));
create policy minuti_requests_update on public.minuti_painel_requests for update to authenticated
using (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and (m.role='admin' or (m.role='employee' and created_by=(select auth.uid())))))
with check (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and (m.role='admin' or (m.role='employee' and created_by=(select auth.uid())))));
create policy minuti_requests_delete on public.minuti_painel_requests for delete to authenticated
using (exists(select 1 from public.minuti_painel_members m where m.user_id=(select auth.uid()) and m.role='admin'));
create function minuti_painel_private.protect_request_author()
returns trigger language plpgsql security invoker set search_path='' as $$
begin
 if new.created_by<>old.created_by or new.created_by_email<>old.created_by_email or new.created_at<>old.created_at then
 raise exception 'A autoria original da solicitação não pode ser alterada';
 end if;
 return new;
end;
$$;
revoke all on function minuti_painel_private.protect_request_author() from public,anon,authenticated;
create trigger minuti_painel_request_author before update on public.minuti_painel_requests
for each row execute function minuti_painel_private.protect_request_author();
commit;
