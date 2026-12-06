-- Run this AFTER the original supabase_setup.sql.
-- No employee login. Staff choose their view in the website.
-- Manager-only actions require a PIN. Change the default PIN below before sharing.

alter table public.uplist_settings
  add column if not exists manager_pin_hash text;

update public.uplist_settings
set manager_pin_hash = encode(digest('2468', 'sha256'), 'hex')
where id=1 and manager_pin_hash is null;

create or replace function public.get_uplist_dashboard()
returns jsonb language plpgsql security definer set search_path=public,extensions
as $$
declare s public.uplist_settings%rowtype; n text; h jsonb; c jsonb;
begin
 select * into s from public.uplist_settings where id=1 for update;
 if s.rotation_day <> current_date then
   update public.uplist_settings set rotation_day=current_date,next_index=0 where id=1 returning * into s;
 end if;
 n:=null;
 if cardinality(s.ranking)>0 then
   for i in 0..cardinality(s.ranking)-1 loop
     if not (s.ranking[((s.next_index+i)%cardinality(s.ranking))+1]=any(s.unavailable)) then
       n:=s.ranking[((s.next_index+i)%cardinality(s.ranking))+1];exit;
     end if;
   end loop;
 end if;
 select coalesce(jsonb_agg(jsonb_build_object('consultant',consultant,'created_at',created_at) order by created_at desc),'[]'::jsonb)
 into h from (select consultant,created_at from public.uplist_walkins where created_at>=current_date::timestamptz order by created_at desc limit 50) x;
 select coalesce(jsonb_object_agg(name,total),'{}'::jsonb) into c
 from (select p.name,count(w.id)::int total from unnest(s.ranking) p(name)
 left join public.uplist_walkins w on w.consultant=p.name and w.created_at>=current_date::timestamptz group by p.name) q;
 return jsonb_build_object('day',s.rotation_day,'ranking',to_jsonb(s.ranking),'unavailable',to_jsonb(s.unavailable),'next_up',n,'history',h,'counts',c);
end $$;

create or replace function public.check_manager_pin(p_pin text)
returns boolean language sql security definer set search_path=public,extensions
as $$ select coalesce((select manager_pin_hash=encode(digest(p_pin,'sha256'),'hex') from public.uplist_settings where id=1),false) $$;

create or replace function public.record_uplist_walkin()
returns jsonb language plpgsql security definer set search_path=public
as $$
declare s public.uplist_settings%rowtype; chosen text; pos integer; total integer;
begin
 select * into s from public.uplist_settings where id=1 for update;
 if s.rotation_day<>current_date then update public.uplist_settings set rotation_day=current_date,next_index=0 where id=1 returning * into s; end if;
 total:=cardinality(s.ranking);chosen:=null;pos:=null;
 if total>0 then
  for i in 0..total-1 loop
   pos:=((s.next_index+i)%total)+1;
   if not (s.ranking[pos]=any(s.unavailable)) then chosen:=s.ranking[pos];exit;end if;
  end loop;
 end if;
 if chosen is null then raise exception 'All consultants are marked unavailable.';end if;
 insert into public.uplist_walkins(consultant,recorded_by) values(chosen,null);
 update public.uplist_settings set next_index=(pos%total) where id=1;
 return jsonb_build_object('consultant',chosen);
end $$;

create or replace function public.set_uplist_ranking(p_ranking text[],p_manager_pin text)
returns void language plpgsql security definer set search_path=public,extensions
as $$
begin
 if not public.check_manager_pin(p_manager_pin) then raise exception 'Incorrect manager PIN.';end if;
 if cardinality(p_ranking)<>3 or not ('Cade'=any(p_ranking)) or not ('Mackenzie'=any(p_ranking)) or not ('Mohammed'=any(p_ranking))
 or (select count(distinct x) from unnest(p_ranking) x)<>3 then
  raise exception 'Ranking must contain Cade, Mackenzie and Mohammed exactly once.';end if;
 update public.uplist_settings set ranking=p_ranking,next_index=0 where id=1;
end $$;

create or replace function public.set_consultant_available(p_name text,p_available boolean,p_manager_pin text)
returns void language plpgsql security definer set search_path=public,extensions
as $$
begin
 if not public.check_manager_pin(p_manager_pin) then raise exception 'Incorrect manager PIN.';end if;
 if p_name not in ('Cade','Mackenzie','Mohammed') then raise exception 'Unknown consultant.';end if;
 if p_available then update public.uplist_settings set unavailable=array_remove(unavailable,p_name) where id=1;
 else update public.uplist_settings set unavailable=array(select distinct unnest(unavailable||array[p_name])) where id=1;end if;
end $$;

create or replace function public.reset_uplist_day(p_manager_pin text)
returns void language plpgsql security definer set search_path=public,extensions
as $$
begin
 if not public.check_manager_pin(p_manager_pin) then raise exception 'Incorrect manager PIN.';end if;
 update public.uplist_settings set rotation_day=current_date,next_index=0 where id=1;
end $$;

-- Allow website visitors to call only these carefully scoped functions.
grant usage on schema public to anon;
grant execute on function public.get_uplist_dashboard() to anon,authenticated;
grant execute on function public.check_manager_pin(text) to anon,authenticated;
grant execute on function public.record_uplist_walkin() to anon,authenticated;
grant execute on function public.set_uplist_ranking(text[],text) to anon,authenticated;
grant execute on function public.set_consultant_available(text,boolean,text) to anon,authenticated;
grant execute on function public.reset_uplist_day(text) to anon,authenticated;

-- Change the default manager PIN 2468 immediately:
-- In Supabase SQL Editor, run this with your own 4-12 digit PIN replacing 9876:
-- update public.uplist_settings set manager_pin_hash=encode(digest('9876','sha256'),'hex') where id=1;
