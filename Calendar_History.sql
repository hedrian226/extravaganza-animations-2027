begin;
create table if not exists public.calendar_history (
 id bigint generated always as identity primary key,
 changed_at timestamptz not null default clock_timestamp(),
 actor text not null,
 kind text not null,
 previous jsonb,
 current_value jsonb,
 version timestamptz not null
);
alter table public.calendar_history enable row level security;
revoke all on public.calendar_history from public, anon, authenticated;
grant select on public.calendar_history to authenticated;
drop policy if exists calendar_admin_history on public.calendar_history;
create policy calendar_admin_history on public.calendar_history for select to authenticated
 using (exists (select 1 from public.calendar_users u where u.user_id=auth.uid() and u.role='admin'));
create or replace function public.log_calendar_change() returns trigger
language plpgsql security definer set search_path='' as $$
declare a jsonb; b jsonb; label text;
begin
 if new.data is distinct from old.data then
   select jsonb_agg(x) into a from (select jsonb_array_elements(old.data) x except all select jsonb_array_elements(new.data)) q;
   select jsonb_agg(x) into b from (select jsonb_array_elements(new.data) x except all select jsonb_array_elements(old.data)) q;
   if coalesce(jsonb_array_length(a),0)>1 or coalesce(jsonb_array_length(b),0)>1 then
     label:='Batch update'; a:=null; b:=null;
   else
     a:=a->0; b:=b->0;
     label:=case when a is null then 'Added' when b is null then 'Deleted' else 'Edited' end;
   end if;
 elsif new.carousel is distinct from old.carousel then
   label:='Carousel'; a:=old.carousel; b:=new.carousel;
 else return new;
 end if;
 insert into public.calendar_history(actor, kind, previous, current_value, version)
 values(coalesce(auth.jwt()->>'email',auth.uid()::text,'Database'),label,a,b,new.updated_at);
 return new;
end $$;
revoke execute on function public.log_calendar_change() from public, anon, authenticated;
drop trigger if exists calendar_history_log on public.calendar_data;
create trigger calendar_history_log after update on public.calendar_data
 for each row execute function public.log_calendar_change();
commit;
