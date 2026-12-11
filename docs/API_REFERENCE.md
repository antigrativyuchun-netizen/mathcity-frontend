# API va xizmatlar inventari

## Hozirgi Supabase Edge qamrovi (2026-12-11)

`mathcity-v1` Edge Function Supabase’da **ACTIVE**. Hozir mavjud route pattern’lar: `GET /health`, `GET /students/me`, `GET /coins/balance`, `GET /lessons`, `GET /ai/conversations`, `GET /ai/conversations/:id` va CORS `OPTIONS`. `/lessons` route’ining hosted RPC’i faqat dars katalogini o‘qiydi, sahifalash va grade/search/category filtrlari bor; javobga savol javobi kiritilmaydi.

Migration branch `c25fb04` qo‘shimcha module-catalog read route’larini va `20261211000800_module_catalog_read.sql` RPC migration’ini qo‘shdi. Backend va PR GitHub Actions tekshiruvlari PASS, ammo Supabase CLI login sessiyasi topilmagani sabab bu migration va yangilangan function hosted project’ga hali deploy qilinmagan. Quyidagi route’lar branch kodi; hozirgi hosted API sifatida ishlatilmasin.

2026-12-11 live smoke test’da `/health` 200, `/api/lessons?page=1&limit=1` 200 va `total=15`; manba backend kodi 411 unikal dars saqlaydi. Statik curriculum importeri tayyor, ammo Supabase CLI login yo‘qligi sabab hosted dry-run/import hali bajarilmadi. Shuning uchun bu route’ni to‘liq katalog sifatida hisoblamang.

Express inventarida 359 ta legacy marshrut/alias qayd etilgan. Supabase implementatsiyasi ularga API yoki business logic parity bermaydi. Flutter ilovasi, admin, lessons progress/quiz/reward yozuvlari, games, AI generation, payment, notification va Google Play webhook migratsiya qilinmagan. Quyidagi Express ro‘yxati source of truth va bajariladigan migration scope’idir; Supabase’da bor deb talqin qilinmasin. Production traffic Render’da qolmoqda.


## MathCity Edge v1

Asosiy manzil `https://jorlwvnjbbzxtvhqcggo.supabase.co/functions/v1/mathcity-v1`.

| Metod va yo‘l | Shartnoma |
| --- | --- |
| `GET /health` | Ochiq worker liveness. DB readiness alohida tekshiriladi. |
| `GET /students/me` | Supabase Bearer token va tasdiqlangan legacy identity talab qiladi. Javobda ID, username, display name, mode, sinf, shahar darajasi va mavjud wallet balansi beriladi. |
| `GET /coins/balance` | Joriy o‘quvchining DB wallet balansi va `Oltin tanga` birligi. |
| `GET /lessons` | Ochiq katalog; `grade` (1–11), `search`/`q`, `category`/`subject`, `page`, `limit` (1–200). 2026-12-11 live total 15; canonical backend source total 411. Static curriculum import pending. Correct answers/shaxsiy savol ma’lumoti javobga chiqmaydi. |
| `GET /ai/conversations` | Faqat joriy o‘quvchining suhbatlari. Parametrlar `search`, `limit` (1–200), `offset`. |
| `GET /ai/conversations/:id` | Faqat egasiga tegishli suhbat va xabarlar. Xabarlar `limit` va `offset` bilan sahifalanadi. |
| `OPTIONS` | Faqat ruxsat berilgan origin’lar uchun CORS preflight. |

`/lessons` marshruti Bearer Auth’siz ham katalogni o‘qiydi; token bo‘lsa, `isCompleted` faqat moslangan o‘quvchi identiteti orqali hisoblanadi. Muvaffaqiyatli javob `{ success: true, data, requestId }`. Xatolar `{ success: false, error: { code }, requestId }`. 401 token yo‘q yoki yaroqsiz, 403 origin yoki ruxsat rad etildi, 404 marshrut yoki profil topilmadi, 405 metod yaroqsiz, 503 RPC ishlamadi. `X-Request-Id` diagnostika uchun. Profil RPC server tokenini ishlatmaydi. PostgREST Supabase foydalanuvchi tokenini tekshiradi.

Quyidagi inventar backend migratsiya branchida saqlangan Express shartnomalaridan olindi. Edge bilan to‘liq marshrut mosligini tekshirish hali zarur.

## Migration branch — deploy kutilmoqda

| Metod va yo‘l | Shartnoma |
| --- | --- |
| `GET /modules?grade=1..11` | Ochiq modul katalogi, qisqa summary va grade filtri. |
| `GET /modules/:id` | Ochiq modul tafsiloti. |
| `GET /modules/:id/lessons` | Ochiq dars metadata va progress holati; savol/test javoblari chiqarilmaydi. Optional Supabase Bearer token bilan progress faqat moslangan joriy o‘quvchidan olinadi. |
| `GET /lessons/modules` | Yuqoridagi module list uchun legacy alias. |
| `GET /lessons/modules/:id/lessons` | Yuqoridagi module lesson list uchun legacy alias. |

Migration `mathcity_v1_list_modules` va `mathcity_v1_module_lessons` security-definer RPC’larini fixed `search_path` va cheklangan `EXECUTE` grant’lari bilan qo‘shadi. Hosted deploymentdan oldin `supabase db push --dry-run`, SQL security testlari va Edge Function deploy bajarilishi kerak.

## Express marshrutlari

359 ta HTTP marshrut va alias. Parametrlar Express sintaksisida berilgan. Payme bazaviy yo‘li server konfiguratsiyasi bilan o‘zgarishi mumkin.

### /api/auth

- `POST /api/auth/register`
- `POST /api/auth/login`
- `POST /api/auth/refresh`
- `POST /api/auth/logout`
- `POST /api/auth/logout-all`
- `POST /api/auth/forgot-password`
- `POST /api/auth/reset-password`
- `POST /api/auth/google`
- `GET /api/auth/me`
- `POST /api/auth/apple`
- `POST /api/auth/apple/callback`
- `GET /api/auth/username-available`
- `GET /api/auth/check-username`
- `GET /api/auth/username-suggestions`
- `POST /api/auth/complete-profile`
- `POST /api/auth/complete-onboarding`
- `DELETE /api/auth/account`
- `GET /api/auth/parental-consent`
- `POST /api/auth/parental-consent`
- `POST /api/auth/parental-consent/revoke`

### /api/eligibility

- `POST /api/eligibility/check`

### /api/lessons

- `GET /api/lessons/stream`
- `GET /api/lessons`
- `GET /api/lessons/modules`
- `GET /api/lessons/modules/:id/lessons`
- `POST /api/lessons/:id/step`
- `POST /api/lessons/:id/test/start`
- `POST /api/lessons/:id/test/save`
- `POST /api/lessons/:id/test/submit`
- `GET /api/lessons/:id`
- `GET /api/lessons/:id/sections/:sectionId`
- `POST /api/lessons/:id/sections/:sectionId/complete`
- `POST /api/lessons/:id/complete`

### /api/modules

- `GET /api/modules`
- `GET /api/modules/:id`
- `GET /api/modules/:id/lessons`

### /api/practice

- `GET /api/practice/session`
- `GET /api/practice/test`
- `POST /api/practice/submit`
- `POST /api/practice/answer`
- `POST /api/practice/test/submit`

### /api/games

- `GET /api/games/status`
- `POST /api/games/start`
- `POST /api/games/:id/start`
- `GET /api/games`
- `GET /api/games/results/recent`
- `GET /api/games/house-building`
- `POST /api/games/house-building/buy`
- `POST /api/games/house-building/place`
- `POST /api/games/house-building/move`
- `POST /api/games/house-building/rotate`
- `POST /api/games/house-building/sell`
- `POST /api/games/house-building/build`
- `POST /api/games/finish`
- `POST /api/games/:key/finish`
- `POST /api/games/:key/result`
- `GET /api/games/kosmik-hisob/question`
- `GET /api/games/kasrlar-jangi/question`
- `POST /api/games/hint`
- `GET /api/games/cars`
- `POST /api/games/cars/:key/buy`
- `POST /api/games/cars/:key/customize`
- `POST /api/games/cars/:key/repair`
- `POST /api/games/drift/score`
- `GET /api/games/drift/leaderboard`

### /api/ai

- `GET /api/ai/quota`
- `GET /api/ai/conversations`
- `GET /api/ai/conversations/:id`
- `POST /api/ai/conversations`
- `PATCH /api/ai/conversations/:id`
- `DELETE /api/ai/conversations/:id`
- `POST /api/ai/conversations/batch-delete`
- `POST /api/ai/conversations/restore`
- `GET /api/ai/unrecognized`
- `POST /api/ai/chat`
- `POST /api/ai/chat/stream`
- `POST /api/ai/feedback`
- `POST /api/ai/report`
- `POST /api/ai/chat/image`
- `POST /api/ai/solve-image`
- `POST /api/ai/chat/voice`
- `POST /api/ai/solve-voice`
- `POST /api/ai/voice/learn-correction`
- `POST /api/ai/solve`
- `POST /api/ai/explain`
- `GET /api/ai/history`
- `POST /api/ai/ask`

### /api/city

- `GET /api/city`
- `GET /api/city/shop`
- `POST /api/city/purchase`
- `POST /api/city/citizens/recruit`
- `POST /api/city/car/upgrade`
- `POST /api/city/sync`

### /api/coins

- `GET /api/coins/balance`

### /api/xp

- `GET /api/xp`

### /api/tasks

- `GET /api/tasks`
- `GET /api/tasks/today`
- `POST /api/tasks/:key/claim`
- `POST /api/tasks/missions/:key/claim`

### /api/daily-tasks

- `GET /api/daily-tasks`
- `GET /api/daily-tasks/today`
- `POST /api/daily-tasks/:key/claim`
- `POST /api/daily-tasks/missions/:key/claim`

### /api/missions

- `GET /api/missions`
- `GET /api/missions/today`
- `POST /api/missions/:key/claim`
- `POST /api/missions/missions/:key/claim`

### /api/achievements

- `GET /api/achievements`
- `POST /api/achievements/:key/claim`

### /api/analytics

- `GET /api/analytics`
- `GET /api/analytics/stats`

### /api/stats

- `GET /api/stats`
- `GET /api/stats/stats`

### /api/profile

- `GET /api/profile/summary`
- `GET /api/profile/weekly`
- `GET /api/profile/study-history`
- `POST /api/profile/heartbeat`
- `ALL /api/profile/settings`
- `ALL /api/profile/reminders`

### /api/activity

- `GET /api/activity/week`
- `GET /api/activity/weekly`
- `GET /api/activity/today`
- `POST /api/activity/heartbeat`

### /api/settings

- `GET /api/settings`
- `PATCH /api/settings`
- `GET /api/settings/export`
- `GET /api/settings/export-data`
- `DELETE /api/settings`
- `DELETE /api/settings/account`
- `POST /api/settings/account-deletion-request`
- `POST /api/settings/parent-delete-request`
- `GET /api/settings/account-deletion-status/:requestId`

### /api/students

- `GET /api/students/profile`
- `GET /api/students/me`
- `GET /api/students/leaderboard/me`
- `GET /api/students/leaderboard`
- `PUT /api/students/profile`
- `PATCH /api/students/avatar`
- `GET /api/students/export-data`

### /api/subscriptions

- `GET /api/subscriptions/status`
- `POST /api/subscriptions/purchase`
- `POST /api/subscriptions/restore`
- `POST /api/subscriptions/cancel`

### /api/subscriptions/google-play

- `GET /api/subscriptions/google-play/catalog`
- `POST /api/subscriptions/google-play/intent`
- `POST /api/subscriptions/google-play/sync`
- `POST /api/subscriptions/google-play/verify`
- `POST /api/subscriptions/google-play/restore`
- `POST /api/subscriptions/google-play/rtdn`

### /api/admin

- `POST /api/admin/login`
- `POST /api/admin/change-password`
- `POST /api/admin/logout`
- `GET /api/admin/me`
- `GET /api/admin/dashboard`
- `GET /api/admin/users/growth`
- `GET /api/admin/reports/plans`
- `GET /api/admin/students`
- `GET /api/admin/students/stats`
- `GET /api/admin/students/:id`
- `GET /api/admin/users/:id`
- `POST /api/admin/students/:id/bonus`
- `POST /api/admin/students/:id/grant-plan`
- `POST /api/admin/users/:id/subscription`
- `POST /api/admin/students/:id/grant-coins`
- `POST /api/admin/students/bulk-grant-coins`
- `GET /api/admin/support/conversations`
- `GET /api/admin/support/threads`
- `GET /api/admin/support/unread-count`
- `GET /api/admin/support/:threadId/messages`
- `GET /api/admin/support/threads/:threadId/messages`
- `GET /api/admin/support/threads/:threadId`
- `POST /api/admin/support/upload-audio`
- `POST /api/admin/support/:threadId/messages`
- `POST /api/admin/support/threads/:threadId/reply`
- `POST /api/admin/support/threads/:threadId/messages`
- `DELETE /api/admin/support/:threadId/messages/:messageId`
- `DELETE /api/admin/support/threads/:threadId/messages/:messageId`
- `DELETE /api/admin/support/messages/:messageId`
- `POST /api/admin/support/:threadId/read`
- `POST /api/admin/support/threads/:threadId/read`
- `PATCH /api/admin/support/:threadId/status`
- `PATCH /api/admin/support/threads/:threadId/status`
- `POST /api/admin/users/:id/coins`
- `POST /api/admin/students/:id/coins`
- `POST /api/admin/users/:id/xp`
- `POST /api/admin/students/:id/xp`
- `POST /api/admin/users/:id/gift-plan`
- `POST /api/admin/students/:id/gift-plan`
- `POST /api/admin/users/:id/subscription/revoke`
- `POST /api/admin/students/:id/revoke-plan`
- `GET /api/admin/sms-logs`
- `POST /api/admin/students/:id/reset-password`
- `DELETE /api/admin/students/:id`
- `PATCH /api/admin/students/:id/block`
- `PATCH /api/admin/students/:id/unblock`
- `GET /api/admin/finance/overview`
- `GET /api/admin/finance/summary`
- `GET /api/admin/finance/billing`
- `GET /api/admin/finance/subscriptions`
- `POST /api/admin/finance/subscriptions/:userId/cancel`
- `GET /api/admin/revenue/overview`
- `POST /api/admin/revenue/transactions`
- `POST /api/admin/revenue/transactions/:txId/status`
- `GET /api/admin/revenue/export.csv`
- `GET /api/admin/finance/transactions`
- `GET /api/admin/finance/transactions/export`
- `GET /api/admin/finance/transactions/:id`
- `POST /api/admin/finance/transactions/:id/refund`
- `GET /api/admin/finance/owner-card`
- `PUT /api/admin/finance/owner-card`
- `GET /api/admin/payments/transactions`
- `GET /api/admin/subscriptions`
- `GET /api/admin/questions`
- `POST /api/admin/questions`
- `GET /api/admin/questions/:id`
- `PUT /api/admin/questions/:id`
- `PATCH /api/admin/questions/:id/publish`
- `PATCH /api/admin/questions/:id/unpublish`
- `DELETE /api/admin/questions/:id`
- `GET /api/admin/questions/template.csv`
- `POST /api/admin/questions/import`
- `GET /api/admin/lessons`
- `GET /api/admin/lessons/:id`
- `POST /api/admin/lessons`
- `PUT /api/admin/lessons/:id`
- `PATCH /api/admin/lessons/:id/publish`
- `PATCH /api/admin/lessons/:id/unpublish`
- `DELETE /api/admin/lessons/:id`
- `GET /api/admin/audit-logs`
- `GET /api/admin/unrecognized-queries`
- `POST /api/admin/ads/upload-image`
- `POST /api/admin/announcements/upload-image`
- `GET /api/admin/announcements`
- `GET /api/admin/ads`
- `PUT /api/admin/announcements/reorder`
- `PUT /api/admin/ads/reorder`
- `POST /api/admin/announcements`
- `POST /api/admin/ads`
- `PUT /api/admin/announcements/:id`
- `PUT /api/admin/ads/:id`
- `DELETE /api/admin/announcements/:id`
- `DELETE /api/admin/ads/:id`
- `PATCH /api/admin/announcements/:id/toggle`
- `PATCH /api/admin/ads/:id/toggle`
- `GET /api/admin/contest`
- `PUT /api/admin/contest`
- `POST /api/admin/contest/finalize`
- `GET /api/admin/ai/analytics`
- `GET /api/admin/ai/logs`
- `GET /api/admin/ai/reports`
- `PATCH /api/admin/ai/reports/:id`
- `GET /api/admin/ai/review-queue`
- `POST /api/admin/ai/review-queue/:logId/resolve`
- `GET /api/admin/ai/knowledge`
- `POST /api/admin/ai/knowledge/upload-image`
- `POST /api/admin/ai/knowledge`
- `PUT /api/admin/ai/knowledge/:id`
- `PATCH /api/admin/ai/knowledge/:id/toggle`
- `POST /api/admin/ai/knowledge/bulk-import`
- `POST /api/admin/ai/knowledge/seed-200`
- `POST /api/admin/ai/knowledge/generate`
- `DELETE /api/admin/ai/knowledge/:id`
- `GET /api/admin/finance/bonuses`
- `POST /api/admin/finance/bonuses`
- `GET /api/admin/security/status`
- `GET /api/admin/security/events`
- `GET /api/admin/security/blocked-ips`
- `POST /api/admin/security/block-ip`
- `POST /api/admin/security/unblock-ip`
- `GET /api/admin/security/online-users`
- `POST /api/admin/security/2fa/toggle`
- `GET /api/admin/settings/discount`
- `PUT /api/admin/settings/discount`
- `GET /api/admin/settings/platform`
- `PUT /api/admin/settings/platform`
- `GET /api/admin/games/house/catalog`
- `POST /api/admin/games/house/upload-model`
- `POST /api/admin/games/house/upload-thumbnail`
- `POST /api/admin/games/house/catalog`
- `PUT /api/admin/games/house/catalog/reorder`
- `POST /api/admin/games/house/catalog/bulk`
- `GET /api/admin/games/house/catalog/export`
- `POST /api/admin/games/house/catalog/import`
- `PUT /api/admin/games/house/catalog/:id`
- `POST /api/admin/games/house/catalog/:id/duplicate`
- `DELETE /api/admin/games/house/catalog/:id`

### /api/payments

- `POST /api/payments/username-lookup`
- `POST /api/payments/create-order`
- `POST /api/payments/click/create-invoice`
- `POST /api/payments/click/prepare`
- `POST /api/payments/click/complete`
- `GET /api/payments/status/:orderId`
- `POST /api/payments/confirm-order`
- `ALL /api/payments/payme`
- `ALL /api/payments/payme/webhook`

### /api/billing/payme

- `ALL /api/billing/payme`

### /api/media

- `POST /api/media/upload-file`
- `GET /api/media/files/:filename`
- `POST /api/media/upload`

### /api/exercises

- `GET /api/exercises`

### /api/announcements, /api/ads

- `GET /api/announcements/active`
- `GET /api/ads/active`
- `POST /api/announcements/:id/dismiss`
- `POST /api/ads/:id/dismiss`
- `POST /api/announcements/:id/view`
- `POST /api/ads/:id/view`
- `POST /api/announcements/:id/impression`
- `POST /api/ads/:id/impression`
- `POST /api/announcements/:id/click`
- `POST /api/ads/:id/click`
- `GET /api/announcements/:id`
- `GET /api/ads/:id`

### /api/pricing

- `GET /api/pricing`

### /api/user/offer, /api/users/offer, /user/offer

- `GET /api/user/offer`
- `GET /api/users/offer`
- `GET /user/offer`

### /api/promotions

- `GET /api/promotions/new-user`
- `PATCH /api/promotions/test-set-created-at`

### /api/pro-lessons

- `GET /api/pro-lessons/overview`
- `GET /api/pro-lessons/lesson/:id`
- `POST /api/pro-lessons/lesson/:id/complete`

### /api/support

- `GET /api/support/unread-count`
- `GET /api/support/messages`
- `GET /api/support/thread`
- `POST /api/support/upload-audio`
- `POST /api/support/send`
- `POST /api/support/messages`
- `DELETE /api/support/messages/:messageId`
- `POST /api/support/read`

### Ilova darajasidagi marshrutlar

- `OPTIONS *`
- `GET /health`
- `GET /ready`
- `GET /health/live`
- `GET /health/ready`
- `GET /api/health`
- `GET /api/me`
- `GET /me`
- `GET /api/users/me`
- `GET /api/users/check-username`
- `GET /api/users/username-available`
- `GET /api/leaderboard/me`
- `GET /leaderboard/me`
- `GET /api/leaderboard`
- `GET /leaderboard`
- `PATCH /api/users/me/avatar`
- `PATCH /api/students/avatar`
- `GET /api/me/export`
- `GET /api/me/export-data`
- `DELETE /api/me`
- `DELETE /api/users/me`
- `GET /admin`
- `GET /admin/*`
- `GET /privacy.html`
- `GET /privacy-policy.html`
- `GET /terms.html`
- `GET /terms-of-service.html`
- `GET /account-deletion.html`
- `GET /delete-account.html`
- `GET *`
