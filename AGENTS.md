# Cloud Agent instructions

## Repository

Clerk Chat Public API helpers live under `scripts/`. No Node install required.

## Secrets

- `CLERK_CHAT_API_KEY` — Clerk Chat → Settings → Data → API (Ultimate). Must be set on the **Cloud Agent environment**, not only app secrets.

## Testing

```bash
chmod +x scripts/clerk-chat.sh
./scripts/clerk-chat.sh draft-campaign    # no key required
./scripts/clerk-chat.sh verify            # requires key
```

Do **not** run `send-campaign` unless the user explicitly approves a live HR/campaign send.

## Egress

`web-api.clerk.chat` must be reachable (or allowlisted).