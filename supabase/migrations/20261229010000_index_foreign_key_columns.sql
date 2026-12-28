-- Cover every foreign-key column identified by the Supabase advisor.
-- These indexes improve joins and parent-row delete/update checks.
create index if not exists idx_parent_student_links_student_id on public.parent_student_links(student_id);
create index if not exists idx_learning_items_course_id on public.learning_items(course_id);
create index if not exists idx_attendance_marked_by on public.attendance(marked_by);
create index if not exists idx_fee_records_recorded_by on public.fee_records(recorded_by);
create index if not exists idx_fee_records_student_id on public.fee_records(student_id);
create index if not exists idx_notices_created_by on public.notices(created_by);
create index if not exists idx_student_account_links_student_id on public.student_account_links(student_id);
create index if not exists idx_course_enrollments_course_id on public.course_enrollments(course_id);
create index if not exists idx_assessment_responses_question_id on public.assessment_responses(question_id);
create index if not exists idx_live_sessions_course_id on public.live_sessions(course_id);
create index if not exists idx_live_sessions_created_by on public.live_sessions(created_by);
create index if not exists idx_learning_progress_learning_item_id on public.learning_progress(learning_item_id);
create index if not exists idx_student_discounts_course_id on public.student_discounts(course_id);
create index if not exists idx_student_discounts_created_by on public.student_discounts(created_by);
create index if not exists idx_book_orders_book_id on public.book_orders(book_id);
