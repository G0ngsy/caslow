-- Identity and monthly processing marker. Historical expenses survive cancellation.
alter table public.expenses add column if not exists recurring_expense_id uuid;
alter table public.recurring_expenses add column if not exists last_processed_month date;

-- Link only unambiguous legacy occurrences; preserve all existing rows.
with candidates as (
  select e.id as expense_id, r.id as rule_id, e.date,
    count(*) over (partition by e.id) as rule_count,
    count(*) over (partition by r.id, e.date) as expense_count
  from public.expenses e join public.recurring_expenses r
    on e.user_id = r.user_id and e.memo = '[정기] ' || r.title
    and e.amount = r.amount and e.category = r.category
  where e.recurring_expense_id is null
)
update public.expenses e set recurring_expense_id = c.rule_id
from candidates c where e.id = c.expense_id and c.rule_count = 1 and c.expense_count = 1;

update public.recurring_expenses r set last_processed_month = x.month
from (select recurring_expense_id, max(date_trunc('month', date)::date) as month
      from public.expenses where recurring_expense_id is not null group by recurring_expense_id) x
where r.id = x.recurring_expense_id and (r.last_processed_month is null or r.last_processed_month < x.month);

create unique index if not exists expenses_recurring_date_uidx
on public.expenses(recurring_expense_id, date);

-- One atomic, service-only operation shared by registration and scheduler.
create or replace function public.process_recurring_expense(p_rule_id uuid, p_today date)
returns setof public.expenses
language plpgsql security invoker set search_path = '' as $$
declare
  r public.recurring_expenses%rowtype;
  month_start date := date_trunc('month', p_today)::date;
  due_date date;
begin
  select * into r from public.recurring_expenses where id = p_rule_id for update;
  if not found or r.day_of_month not between 1 and 31 then return; end if;
  if r.last_processed_month >= month_start then return; end if;
  due_date := month_start + (least(r.day_of_month, extract(day from (month_start + interval '1 month - 1 day'))::integer) - 1);
  if due_date > p_today then return; end if;
  -- Old clients can still have created the transaction themselves.
  if exists (select 1 from public.expenses e where e.user_id = r.user_id and e.recurring_expense_id is null
      and e.date = due_date and e.memo = '[정기] ' || r.title and e.category = r.category and e.amount = r.amount) then
    update public.recurring_expenses set last_processed_month = month_start where id = r.id;
    return;
  end if;
  update public.recurring_expenses set last_processed_month = month_start where id = r.id;
  return query insert into public.expenses(user_id, title, amount, category, memo, date, recurring_expense_id)
  values (r.user_id, r.title, r.amount, r.category, '[정기] ' || r.title, due_date, r.id)
  on conflict (recurring_expense_id, date) do nothing returning *;
end;
$$;
revoke execute on function public.process_recurring_expense(uuid,date) from public, anon, authenticated;
grant execute on function public.process_recurring_expense(uuid,date) to service_role;
