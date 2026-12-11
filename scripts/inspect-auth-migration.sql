\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL search_path = pg_catalog;
SET LOCAL row_security = off;

WITH candidates AS (
  SELECT *, lower(btrim(email)) AS normalized_email,
         coalesce("passwordHash" ~ '^\$2[aby]\$[0-9]{2}\$[./A-Za-z0-9]{53}$', false) AS has_bcrypt
  FROM public.users
), email_collisions AS (
  SELECT count(*) AS groups
  FROM (SELECT normalized_email FROM candidates GROUP BY normalized_email HAVING count(*) > 1) AS duplicates
)
SELECT count(*) AS legacy_users,
       count(*) FILTER (WHERE "isActive") AS active_users,
       count(*) FILTER (WHERE has_bcrypt) AS bcrypt_candidates,
       count(*) FILTER (WHERE nullif("googleId", '') IS NOT NULL) AS google_candidates,
       count(*) FILTER (WHERE nullif("appleId", '') IS NOT NULL) AS apple_candidates,
       count(*) FILTER (WHERE has_bcrypt = false
         AND nullif("googleId", '') IS NULL AND nullif("appleId", '') IS NULL) AS missing_supported_credential,
       count(*) FILTER (WHERE normalized_email = '') AS empty_email,
       (SELECT groups FROM email_collisions) AS normalized_email_collision_groups
FROM candidates;

SELECT (to_regclass('mathcity_private.user_identities') IS NOT NULL AND
        to_regclass('auth.users') IS NOT NULL) AS has_supabase_auth \gset
\if :has_supabase_auth
SELECT (SELECT count(*) FROM auth.users) AS auth_users,
       (SELECT count(*) FROM mathcity_private.user_identities) AS linked_users,
       (SELECT count(*) FROM public.users u
        WHERE NOT EXISTS (SELECT 1 FROM mathcity_private.user_identities i
                          WHERE i.legacy_user_id = u.id)) AS legacy_users_without_link;
\endif
COMMIT;
