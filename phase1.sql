-- 第 1 期資料庫更新：在 SQL Editor 整段執行一次（重複執行亦無妨）
alter table projects add column if not exists date text;
alter table projects add column if not exists notes text;
alter table projects add column if not exists tags jsonb;
alter table photos add column if not exists date text;
alter table photos add column if not exists deleted_at timestamptz;   -- 刪相只作記號，保留記錄

create or replace function app.guard_photo_status() returns trigger language plpgsql security definer set search_path=public as $$
begin
  if app.me() is null then return new; end if;
  if row(new.id,new.company_id,new.project_id,new.uploader,new.taken_at,new.uploaded_at,new.storage_path,new.device,new.client_key)
     is distinct from
     row(old.id,old.company_id,old.project_id,old.uploader,old.taken_at,old.uploaded_at,old.storage_path,old.device,old.client_key) then
    raise exception 'photo origin fields cannot be changed';
  end if;
  if new.deleted_at is distinct from old.deleted_at then
    if not app.is_mgr() then raise exception 'only manager can delete photos'; end if;
    if old.status = 'released' then raise exception 'released photos cannot be deleted'; end if;
  end if;
  if not app.is_mgr() then
    if old.status = 'released' then raise exception 'released photos can only be changed by manager'; end if;
    if new.status = 'released' then raise exception 'only manager can release photos'; end if;
    if old.status = 'reviewed' and new.status = 'draft' then raise exception 'only manager can return a reviewed photo to draft'; end if;
  end if;
  return new;
end $$;

drop trigger if exists au_projects on projects;
create trigger au_projects after insert or update or delete on projects for each row execute function app.audit();
