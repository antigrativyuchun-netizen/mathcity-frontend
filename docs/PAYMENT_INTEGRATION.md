# Obuna va to‘lov integratsiyasi

Billing PR’ida Pro 29 000/348 000 UZS va Max 56 000/672 000 UZS narxlari bor. 7 kunlik 30% chegirma eligibility, konfiguratsiya va avvalgi muvaffaqiyatli to‘lov holatiga bog‘liq. Trial, credentials va entitlement production jadvalida o‘lchanmagan.

- TypeScript’dagi audit qilingan Google Play client, purchase intent, encrypted token, acknowledgment, RTDN, expiry va payment persistence branchga kiritildi.
- Mahalliy PostgreSQL’da 7 ta opt-in billing testi o‘tdi. Click/Payme va Play testlarida haqiqiy to‘lov bajarilmadi. Gemini va billing provider credentials cloud’ga kiritilmadi. Gemini external ishlatilishi uchun amaldagi child-safe provider approval darvozasi saqlanadi.
- Supabase Edge porti, Pub/Sub identity va sandbox end-to-end **BLOCKED**. Portni tasdiqlash uchun test purchase token, Pub/Sub audience/service account va Webhook timestamp/replay validation kerak. DB darajasida unique provider transaction ID va bitta atomic entitlement projection ta’minlanadi.
- Android Play build uchun Play Billing yo‘li saqlanadi. Click/Payme tashqi digital subscription oqimlari hozirgi `Tez kunda` holati bilan platforma talablari bo‘yicha tekshiriladi.
- Admin karta sozlamasi faqat brend, egasi va oxirgi to‘rtta raqamni yuboradi. Bu metadata provider tomonidan tasdiqlangan payout destination hisoblanmaydi.
- Live to‘lov faqat operator ruxsati, platforma compliance, sandbox test, refund va reconciliation sinovlaridan keyin yoqiladi. Merchant secretlari backend vault’da saqlanadi.
