begin;
create or replace function public.public_calendar_2027()
returns jsonb
language sql stable security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'data', coalesce((
      select jsonb_agg(jsonb_build_array(r->0,r->1,r->2,r->3,r->4,r->5) order by pos)
      from jsonb_array_elements(c.data) with ordinality as events(r,pos)
      where r->>4 >= '2027-01-01' and r->>3 <= '2027-12-31'
    ), '[]'::jsonb),
    'colors', c.colors, 'carousel', c.carousel
  ) from public.calendar_data c where c.id = 1;
$$;
revoke all on function public.public_calendar_2027() from public, authenticated;
grant execute on function public.public_calendar_2027() to anon;
commit;
