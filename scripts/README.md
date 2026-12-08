# Clerk Chat — HR campaign prep (API)

Scripts to connect with a **Teams API key**, import employee contacts from CSV, and prepare an HR SMS campaign **without sending** until you explicitly run `send-campaign`.

## Prerequisites

1. **Ultimate** Clerk Chat package with API enabled: **Settings → Data → API** → generate key.
2. **`CLERK_CHAT_API_KEY`** on your **johnaevansjr/clerk** Cloud Agent environment secrets (not in git).
3. TCR / brand registration and assigned SMS numbers (**Settings → Workspace → Phones**).

## Important: lists vs API

The public API can **batch-create contacts** but does **not** document adding them to a named list. Campaigns require an existing list name (`listName`).

**Hybrid workflow (recommended):**

1. In Clerk Chat UI, create a static list, e.g. `HR-All-Staff-Dec2026`.
2. Run `import-csv` to create/update contacts (tags each row with `data.hrListTag`).
3. Add those contacts to the list via **Contacts → Import CSV** with **“Add contacts to a list”**, or bulk-add from the list UI.
4. Edit a draft JSON (`sender`, `listName`, `body`). Scenario drafts:
   - `campaign.hr.draft.json` — SMS channel test
   - `campaign.hr.open-enrollment.draft.json`
   - `campaign.hr.office-closure.draft.json`
   - `campaign.hr.safety-update.draft.json`
5. Run `draft-campaign [file]` to review; run `send-campaign` only after HR/legal approval.

## Commands

```bash
chmod +x scripts/clerk-chat.sh

export CLERK_CHAT_API_KEY='…'   # or set in environment secrets

./scripts/clerk-chat.sh verify
./scripts/clerk-chat.sh import-csv ./your-hr-roster.csv HR-All-Staff-Dec2026
./scripts/clerk-chat.sh draft-campaign
# ./scripts/clerk-chat.sh send-campaign scripts/campaign.hr.draft.json   # live — triggers campaign
```

## CSV format

See `hr-contacts.sample.csv`. Required: `phone`. Optional: `name`, `email`, plus any columns stored under `contact.data`.

## API reference

- Base URL: `https://web-api.clerk.chat`
- Auth header: `apiKey: <your-key>`
- [Create and trigger a campaign](https://clerkchat.mintlify.app/api-reference/campaigns/create-and-trigger-a-campaign)
- [Batch create contacts](https://clerkchat.mintlify.app/api-reference/contacts/create-multiple-contacts)