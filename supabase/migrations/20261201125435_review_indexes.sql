-- Migration: review_indexes
-- Indexes chosen after reviewing unindexed foreign keys:
-- only the ones backed by real queries or by deletes of referenced rows.

-- Deleting a draft version checks this column; reports will group by version.
create index form_submissions_form_version_id_idx
  on public.form_submissions (form_version_id);

-- Partial index: only rows that actually have a branch are indexed,
-- because many submissions may have none.
create index form_submissions_branch_id_idx
  on public.form_submissions (branch_id)
  where branch_id is not null;