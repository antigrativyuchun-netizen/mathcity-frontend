# MathCity AI — Google Play Obuna Holat Mashinasi (State Machine)

## Holatlar O‘tish Diagrammasi

```mermaid
stateDiagram-v2
    [*] --> PURCHASE_PENDING: "Play Store xarid boshlandi (Pending)"
    PURCHASE_PENDING --> ACTIVE: "SUBSCRIPTION_PURCHASED -> Backend /verify + acknowledge"
    PURCHASE_PENDING --> EXPIRED: "To'lov rad etildi"

    ACTIVE --> ACTIVE: "SUBSCRIPTION_RENEWED (muddat uzayadi)"
    ACTIVE --> IN_GRACE_PERIOD: "SUBSCRIPTION_IN_GRACE_PERIOD (Pro/Max saqlanadi)"
    ACTIVE --> CANCELED: "SUBSCRIPTION_CANCELED (muddat tugaguncha Pro/Max faol)"
    ACTIVE --> PAUSED: "SUBSCRIPTION_PAUSED (yopiladi)"
    ACTIVE --> PURCHASE_REPLACED: "Pro -> Max upgrade (linkedPurchaseToken bilan almashadi)"
    ACTIVE --> REVOKED: "SUBSCRIPTION_REVOKED (darhol FREE)"

    IN_GRACE_PERIOD --> ACTIVE: "SUBSCRIPTION_RECOVERED"
    IN_GRACE_PERIOD --> ON_HOLD: "SUBSCRIPTION_ON_HOLD (Pro/Max yopiladi)"
    IN_GRACE_PERIOD --> REVOKED: "SUBSCRIPTION_REVOKED (darhol FREE)"

    ON_HOLD --> ACTIVE: "SUBSCRIPTION_RECOVERED"
    ON_HOLD --> EXPIRED: "SUBSCRIPTION_EXPIRED (FREE ga qaytish)"

    PAUSED --> ACTIVE: "SUBSCRIPTION_RECOVERED / RESTARTED"
    PAUSED --> EXPIRED: "SUBSCRIPTION_EXPIRED"

    CANCELED --> ACTIVE: "SUBSCRIPTION_RESTARTED"
    CANCELED --> EXPIRED: "expiryTime o'tgach -> FREE"

    REVOKED --> [*]
    EXPIRED --> [*]
    PURCHASE_REPLACED --> [*]
```

---

## RTDN Notification Turlari va Server Xatti-harakati

Har bir Google Cloud Pub/Sub xabari (`messageId` idempotent, OIDC token bilan himoyalangan) qabul qilinganda backend **xabarning o‘ziga ko‘r-ko‘rona ishonmaydi**, balki `purchases.subscriptionsv2.get` orqali haqiqiy holatni qayta tekshiradi:

| Notification / Holat | Kiritilgan kod | Foydalanuvchi ta’rifi (`User.plan`) | Izoh |
|---|---|---|---|
| `SUBSCRIPTION_PURCHASED` (4) | `SUBSCRIPTION_STATE_ACTIVE` | `PRO` / `MAX` | Token noyobligi tekshirilgandan va Google tasdiqlagandan keyin faollashadi + `acknowledge` |
| `SUBSCRIPTION_RENEWED` (2) | `SUBSCRIPTION_STATE_ACTIVE` | `PRO` / `MAX` | `expiresAt` yangilanadi |
| `SUBSCRIPTION_IN_GRACE_PERIOD` (6) | `SUBSCRIPTION_STATE_IN_GRACE_PERIOD` | `PRO` / `MAX` (saqlanadi) | Foydalanuvchiga kirish saqlanadi |
| `SUBSCRIPTION_ON_HOLD` (5) | `SUBSCRIPTION_STATE_ON_HOLD` | `FREE` (yopiladi) | Karta/to‘lov tiklanmaguncha yopiladi |
| `SUBSCRIPTION_CANCELED` (3) | `SUBSCRIPTION_STATE_CANCELED` | `PRO` / `MAX` (`expiresAt` gacha) | To‘langan davr oxirigacha huquq saqlanadi, keyin cron orqali `FREE` ga qaytadi |
| `SUBSCRIPTION_EXPIRED` (13) | `SUBSCRIPTION_STATE_EXPIRED` | `FREE` | Muddat tugagan |
| `SUBSCRIPTION_REVOKED` (12) | `SUBSCRIPTION_STATE_REVOKED` | `FREE` (darhol) | Refund / bekor qilingan xarid uchun darhol yopiladi |
| `SUBSCRIPTION_PAUSED` (10) | `SUBSCRIPTION_STATE_PAUSED` | `FREE` | Google Play’da pauza |
| `SUBSCRIPTION_RECOVERED` (1) / `RESTARTED` (7) | `SUBSCRIPTION_STATE_ACTIVE` | `PRO` / `MAX` | Qayta faollashadi |
| Pro → Max Replacement | `PURCHASE_REPLACED` | `MAX` | Eski `linkedPurchaseToken` bazada `SUBSCRIPTION_STATE_EXPIRED` (`autoRenewing=false`) ga o‘tkaziladi; **muddatlar qo‘shilmaydi** |

---

## Qoidalar

1. **Tariflar to‘planmaydi:** `MAX` sotib olinsa `PRO` o‘rnini bosadi; qolgan kunlar qo‘shib berilmaydi (`ReplacementMode.withTimeProration`).
2. **Bepul sinov vs Chegirma:** 30 kunlik bepul foydalanish (`FREE_TRIAL_ACTIVE`) avtomatik ravishda pullik obunaga aylanmaydi; 7 kunlik 30% chegirma (`new-user-30`) faqat server yaratilgan sana bo‘yicha tekshiriladi.
3. **Background Reconciliation:** RTDN yo‘qolgan holatlar uchun `reconcileActiveGooglePlayPurchases` job faol/grace/hold obunalarni davriy Google bilan solishtirib turadi.
