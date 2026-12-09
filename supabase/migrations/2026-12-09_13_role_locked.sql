-- The role is chosen once, and the database is what makes that true.
-- Hiding the control in the app is not enough: a row update straight to the
-- API would still change it.

create or replace function public.lock_account_type()
returns trigger
language plpgsql
as $$
begin
  if old.account_type is not null
     and old.account_type <> ''
     and new.account_type is distinct from old.account_type then
    raise exception 'account_type is set once and cannot be changed'
      using errcode = 'check_violation';
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_lock_account_type on public.profiles;
create trigger profiles_lock_account_type
  before update of account_type on public.profiles
  for each row execute function public.lock_account_type();
