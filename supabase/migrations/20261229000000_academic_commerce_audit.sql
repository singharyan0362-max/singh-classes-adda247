-- Applied to Supabase project edgilxpkxutlkvlbsyzi on 2026-12-29.
-- Academic, commerce, discounts and audit modules for Singh Classes.
create table public.course_enrollments (
 id uuid primary key default gen_random_uuid(), student_id uuid not null references public.students(id) on delete cascade,
 course_id uuid not null references public.courses(id) on delete cascade,
 status text not null default 'active' check(status in ('pending','active','completed','cancelled')),
 enrolled_at timestamptz not null default now(), unique(student_id,course_id)
);
create table public.assessments (
 id uuid primary key default gen_random_uuid(), course_id uuid references public.courses(id) on delete set null,
 title text not null, description text not null default '', duration_minutes integer check(duration_minutes is null or duration_minutes between 1 and 600),
 total_marks numeric(8,2) not null default 0 check(total_marks>=0), published boolean not null default false,
 starts_at timestamptz, ends_at timestamptz, created_at timestamptz not null default now(),
 check(ends_at is null or starts_at is null or ends_at>starts_at)
);
create table public.assessment_questions (
 id uuid primary key default gen_random_uuid(), assessment_id uuid not null references public.assessments(id) on delete cascade,
 prompt text not null, question_type text not null default 'short' check(question_type in ('mcq','short','long','true_false')),
 options jsonb not null default '[]'::jsonb, marks numeric(8,2) not null default 1 check(marks>=0),
 position integer not null default 0, created_at timestamptz not null default now()
);
create table public.assessment_attempts (
 id uuid primary key default gen_random_uuid(), assessment_id uuid not null references public.assessments(id) on delete cascade,
 student_id uuid not null references public.students(id) on delete cascade,
 status text not null default 'in_progress' check(status in ('in_progress','submitted','evaluated')),
 started_at timestamptz not null default now(), submitted_at timestamptz, score numeric(8,2) check(score is null or score>=0),
 feedback text, unique(assessment_id,student_id)
);
create table public.assessment_responses (
 id uuid primary key default gen_random_uuid(), attempt_id uuid not null references public.assessment_attempts(id) on delete cascade,
 question_id uuid not null references public.assessment_questions(id) on delete cascade,
 response_text text not null default '', awarded_marks numeric(8,2) check(awarded_marks is null or awarded_marks>=0),
 teacher_feedback text, unique(attempt_id,question_id)
);
create table public.live_sessions (
 id uuid primary key default gen_random_uuid(), course_id uuid references public.courses(id) on delete set null,
 title text not null, description text not null default '', starts_at timestamptz not null, ends_at timestamptz not null,
 meeting_url text, status text not null default 'scheduled' check(status in ('scheduled','live','completed','cancelled')),
 created_by uuid references public.profiles(id) on delete set null, created_at timestamptz not null default now(), check(ends_at>starts_at)
);
create table public.learning_progress (
 id uuid primary key default gen_random_uuid(), student_id uuid not null references public.students(id) on delete cascade,
 learning_item_id uuid not null references public.learning_items(id) on delete cascade,
 status text not null default 'not_started' check(status in ('not_started','in_progress','completed')),
 completed_at timestamptz, updated_at timestamptz not null default now(), unique(student_id,learning_item_id)
);
create table public.coupons (
 id uuid primary key default gen_random_uuid(), code text not null unique, description text not null default '',
 discount_type text not null check(discount_type in ('percent','fixed')), discount_value numeric(10,2) not null check(discount_value>0),
 max_redemptions integer check(max_redemptions is null or max_redemptions>0), starts_at timestamptz, expires_at timestamptz,
 active boolean not null default false, created_at timestamptz not null default now(),
 check(expires_at is null or starts_at is null or expires_at>starts_at), check(discount_type<>'percent' or discount_value<=100)
);
create table public.student_discounts (
 id uuid primary key default gen_random_uuid(), student_id uuid not null references public.students(id) on delete cascade,
 course_id uuid references public.courses(id) on delete cascade, discount_type text not null check(discount_type in ('percent','fixed')),
 discount_value numeric(10,2) not null check(discount_value>0), reason text not null default '',
 starts_at timestamptz not null default now(), expires_at timestamptz, created_by uuid references public.profiles(id) on delete set null,
 created_at timestamptz not null default now(), check(expires_at is null or expires_at>starts_at),
 check(discount_type<>'percent' or discount_value<=100)
);
create table public.book_catalog (
 id uuid primary key default gen_random_uuid(), title text not null, author text not null default '',
 description text not null default '', class_name text, subject text, price_paise integer not null default 0 check(price_paise>=0),
 stock_quantity integer check(stock_quantity is null or stock_quantity>=0), cover_url text, published boolean not null default false,
 created_at timestamptz not null default now()
);
create table public.book_orders (
 id uuid primary key default gen_random_uuid(), student_id uuid not null references public.students(id) on delete restrict,
 book_id uuid not null references public.book_catalog(id) on delete restrict, quantity integer not null default 1 check(quantity between 1 and 50),
 unit_price_paise integer not null check(unit_price_paise>=0),
 order_status text not null default 'requested' check(order_status in ('requested','confirmed','packed','shipped','delivered','cancelled')),
 payment_status text not null default 'pending' check(payment_status in ('pending','paid','failed','refunded','cash_on_delivery')),
 payment_reference text, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table public.audit_events (
 id bigint generated always as identity primary key, actor_id uuid, action text not null check(action in ('INSERT','UPDATE','DELETE')),
 table_name text not null, record_id text, created_at timestamptz not null default now()
);
alter table public.course_enrollments enable row level security;
alter table public.assessments enable row level security;
alter table public.assessment_questions enable row level security;
alter table public.assessment_attempts enable row level security;
alter table public.assessment_responses enable row level security;
alter table public.live_sessions enable row level security;
alter table public.learning_progress enable row level security;
alter table public.coupons enable row level security;
alter table public.student_discounts enable row level security;
alter table public.book_catalog enable row level security;
alter table public.book_orders enable row level security;
alter table public.audit_events enable row level security;

-- Student/parent reads are scoped through explicit account links.
create policy enrollments_read on public.course_enrollments for select to authenticated using (
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))
 or exists(select 1 from public.student_account_links l where l.student_id=course_enrollments.student_id and l.account_id=(select auth.uid()))
 or exists(select 1 from public.parent_student_links l where l.student_id=course_enrollments.student_id and l.parent_id=(select auth.uid()))
);
create policy enrollments_insert_staff on public.course_enrollments for insert to authenticated with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy enrollments_update_staff on public.course_enrollments for update to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy enrollments_delete_staff on public.course_enrollments for delete to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

create policy assessments_read on public.assessments for select to authenticated using(published=true or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy assessments_insert_staff on public.assessments for insert to authenticated with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy assessments_update_staff on public.assessments for update to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy assessments_delete_staff on public.assessments for delete to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

create policy questions_read on public.assessment_questions for select to authenticated using(
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))
 or exists(select 1 from public.assessments a where a.id=assessment_id and a.published=true)
);
create policy questions_insert_staff on public.assessment_questions for insert to authenticated with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy questions_update_staff on public.assessment_questions for update to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy questions_delete_staff on public.assessment_questions for delete to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

create policy attempts_read on public.assessment_attempts for select to authenticated using(
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))
 or exists(select 1 from public.student_account_links l where l.student_id=course_enrollments.student_id and l.account_id=(select auth.uid()))
 or exists(select 1 from public.parent_student_links l where l.student_id=course_enrollments.student_id and l.parent_id=(select auth.uid()))
);
create policy attempts_insert_staff on public.assessment_attempts for insert to authenticated with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy attempts_update_staff on public.assessment_attempts for update to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy attempts_delete_staff on public.assessment_attempts for delete to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

create policy responses_read on public.assessment_responses for select to authenticated using(
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))
 or exists(select 1 from public.assessment_attempts a join public.student_account_links l on l.student_id=a.student_id where a.id=attempt_id and l.account_id=(select auth.uid()))
 or exists(select 1 from public.assessment_attempts a join public.parent_student_links l on l.student_id=a.student_id where a.id=attempt_id and l.parent_id=(select auth.uid()))
);
create policy responses_insert_staff on public.assessment_responses for insert to authenticated with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy responses_update_staff on public.assessment_responses for update to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy responses_delete_staff on public.assessment_responses for delete to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

create policy live_sessions_read on public.live_sessions for select to authenticated using(status in ('scheduled','live','completed') or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy live_sessions_insert_staff on public.live_sessions for insert to authenticated with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy live_sessions_update_staff on public.live_sessions for update to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy live_sessions_delete_staff on public.live_sessions for delete to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

create policy progress_read on public.learning_progress for select to authenticated using(
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))
 or exists(select 1 from public.student_account_links l where l.student_id=course_enrollments.student_id and l.account_id=(select auth.uid()))
 or exists(select 1 from public.parent_student_links l where l.student_id=course_enrollments.student_id and l.parent_id=(select auth.uid()))
);
create policy progress_insert_staff on public.learning_progress for insert to authenticated with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy progress_update_staff on public.learning_progress for update to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher')));
create policy progress_delete_staff on public.learning_progress for delete to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

create policy coupons_read on public.coupons for select to authenticated using(active=true or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
create policy coupons_insert_owner on public.coupons for insert to authenticated with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner'));
create policy coupons_update_owner on public.coupons for update to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner')) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner'));
create policy coupons_delete_owner on public.coupons for delete to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner'));

create policy discounts_read_scoped on public.student_discounts for select to authenticated using(
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))
 or exists(select 1 from public.student_account_links l where l.student_id=course_enrollments.student_id and l.account_id=(select auth.uid()))
 or exists(select 1 from public.parent_student_links l where l.student_id=course_enrollments.student_id and l.parent_id=(select auth.uid()))
);
create policy discounts_insert_staff on public.student_discounts for insert to authenticated with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
create policy discounts_update_staff on public.student_discounts for update to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
create policy discounts_delete_staff on public.student_discounts for delete to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));

create policy books_read on public.book_catalog for select to authenticated using(published=true or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
create policy books_insert_staff on public.book_catalog for insert to authenticated with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
create policy books_update_staff on public.book_catalog for update to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
create policy books_delete_owner on public.book_catalog for delete to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner'));

create policy orders_read_scoped on public.book_orders for select to authenticated using(
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin','teacher'))
 or exists(select 1 from public.student_account_links l where l.student_id=course_enrollments.student_id and l.account_id=(select auth.uid()))
 or exists(select 1 from public.parent_student_links l where l.student_id=course_enrollments.student_id and l.parent_id=(select auth.uid()))
);
create policy orders_insert_staff on public.book_orders for insert to authenticated with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
create policy orders_update_staff on public.book_orders for update to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('owner','admin')));
create policy orders_delete_owner on public.book_orders for delete to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner'));

create policy audit_events_owner_read on public.audit_events for select to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role='owner'));
create or replace function public.write_audit_event() returns trigger language plpgsql security definer set search_path=public as $$
declare rid text;
begin
 if TG_OP='DELETE' then rid:=coalesce(to_jsonb(OLD)->>'id',to_jsonb(OLD)->>'student_id',to_jsonb(OLD)->>'account_id');
 else rid:=coalesce(to_jsonb(NEW)->>'id',to_jsonb(NEW)->>'student_id',to_jsonb(NEW)->>'account_id'); end if;
 insert into public.audit_events(actor_id,action,table_name,record_id) values((select auth.uid()),TG_OP,TG_TABLE_NAME,rid);
 if TG_OP='DELETE' then return OLD; else return NEW; end if;
end; $$;
revoke all on function public.write_audit_event() from public,anon,authenticated;
grant execute on function public.write_audit_event() to postgres;
create trigger audit_students after insert or update or delete on public.students for each row execute function public.write_audit_event();
create trigger audit_courses after insert or update or delete on public.courses for each row execute function public.write_audit_event();
create trigger audit_fee_records after insert or update or delete on public.fee_records for each row execute function public.write_audit_event();
create trigger audit_book_orders after insert or update or delete on public.book_orders for each row execute function public.write_audit_event();
create trigger audit_live_sessions after insert or update or delete on public.live_sessions for each row execute function public.write_audit_event();
create index idx_enrollments_student on public.course_enrollments(student_id);
create index idx_assessments_course on public.assessments(course_id);
create index idx_questions_assessment_position on public.assessment_questions(assessment_id,position);
create index idx_attempts_student on public.assessment_attempts(student_id);
create index idx_live_sessions_starts_at on public.live_sessions(starts_at);
create index idx_progress_student on public.learning_progress(student_id);
create index idx_student_discounts_student on public.student_discounts(student_id);
create index idx_book_orders_student on public.book_orders(student_id);
create index idx_book_orders_status on public.book_orders(order_status,payment_status);
create index idx_audit_events_created_at on public.audit_events(created_at desc);
