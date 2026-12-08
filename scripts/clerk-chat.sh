#!/usr/bin/env bash
# Clerk Chat Public API helpers — HR campaign prep (verify, import, draft).
# Requires CLERK_CHAT_API_KEY in the environment (header: apiKey).
set -euo pipefail

BASE_URL="${CLERK_CHAT_API_BASE:-https://web-api.clerk.chat}"
API_KEY="${CLERK_CHAT_API_KEY:-}"

die() {
  echo "error: $*" >&2
  exit 1
}

require_key() {
  [[ -n "$API_KEY" ]] || die "CLERK_CHAT_API_KEY is not set. Add it in your Cloud Agent environment secrets, then re-run."
}

api() {
  local method="$1"
  local path="$2"
  shift 2
  curl -sS -X "$method" \
    -H "apiKey: ${API_KEY}" \
    -H "Content-Type: application/json" \
    "$@" \
    "${BASE_URL}${path}"
}

cmd_verify() {
  require_key
  echo "Checking API key against GET /public/inboxes ..."
  local resp http_code body
  body="$(mktemp)"
  http_code="$(curl -sS -o "$body" -w "%{http_code}" \
    -H "apiKey: ${API_KEY}" \
    "${BASE_URL}/public/inboxes?limit=50")"
  if [[ "$http_code" == "401" ]]; then
    rm -f "$body"
    die "Unauthorized (401). Regenerate the key under Clerk Chat → Settings → Data → API."
  fi
  if [[ "$http_code" != "200" ]]; then
    cat "$body" >&2
    rm -f "$body"
    die "Unexpected HTTP ${http_code} from /public/inboxes"
  fi
  echo "OK — authenticated. SMS inboxes:"
  if command -v jq >/dev/null 2>&1; then
    jq -r '.data[]? | "  \(.phone // "no-phone")  \(.name // "—")  id=\(.id)"' "$body"
    local total
    total="$(jq -r '.total // 0' "$body")"
    echo "Total inboxes (this page set): ${total}"
  else
    cat "$body"
  fi
  rm -f "$body"
}

# Import CSV with columns: name, phone, email (optional), plus extra → contact.data
cmd_import_csv() {
  local csv="${1:-}"
  local list_tag="${2:-HR-All-Staff-Dec2026}"
  [[ -n "$csv" && -f "$csv" ]] || die "usage: $0 import-csv <file.csv> [list_tag_for_data_field]"
  require_key

  if ! command -v python3 >/dev/null 2>&1; then
    die "python3 is required for CSV parsing"
  fi

  local payload_file
  payload_file="$(mktemp)"
  python3 - "$csv" "$list_tag" >"$payload_file" <<'PY'
import csv, json, sys
path, list_tag = sys.argv[1], sys.argv[2]
contacts = []
with open(path, newline="", encoding="utf-8-sig") as f:
    reader = csv.DictReader(f)
    for row in reader:
        phone = (row.get("phone") or row.get("Phone") or "").strip()
        if not phone:
            continue
        name = (row.get("name") or row.get("Name") or "").strip() or None
        email = (row.get("email") or row.get("Email") or "").strip() or None
        data = {"hrListTag": list_tag}
        for k, v in row.items():
            if k.lower() in ("name", "phone", "email"):
                continue
            if v and str(v).strip():
                data[k] = str(v).strip()
        entry = {"phone": phone, "public": False, "data": data}
        if name:
            entry["name"] = name
        if email:
            entry["email"] = email
        contacts.append(entry)
if not contacts:
    raise SystemExit("No rows with phone numbers found")
chunk_size = 100
for i in range(0, len(contacts), chunk_size):
    print(json.dumps({"contacts": contacts[i:i+chunk_size]}))
PY

  local chunk_count=0 total_created=0
  while IFS= read -r chunk_json; do
    chunk_count=$((chunk_count + 1))
    echo "POST /public/contacts/batch (chunk ${chunk_count}) ..."
    resp="$(api POST /public/contacts/batch -d "$chunk_json")"
    if command -v jq >/dev/null 2>&1; then
      n="$(echo "$resp" | jq -r '.total // (.data | length) // 0')"
      total_created=$((total_created + n))
      echo "  created/returned: ${n}"
    else
      echo "$resp"
    fi
  done < "$payload_file"
  rm -f "$payload_file"
  echo "Done. Imported ${total_created} contact(s) with data.hrListTag=${list_tag}."
  echo "Next: in Clerk Chat UI, create static list \"${list_tag}\" and add contacts (CSV import with 'Add to list', or filter on hrListTag)."
}

cmd_draft_campaign() {
  local draft="${1:-$(dirname "$0")/campaign.hr.draft.json}"
  [[ -f "$draft" ]] || die "Draft file not found: $draft"
  echo "DRY RUN — will NOT POST /public/campaigns"
  echo "Payload that would be sent when you run: $0 send-campaign $draft"
  echo "---"
  if command -v jq >/dev/null 2>&1; then
    jq 'del(.notes) | {sender, listName, body, mediaUrls, name, timestamp}' "$draft"
  else
    cat "$draft"
  fi
  echo "---"
  echo "To send later (after approval): CLERK_CHAT_API_KEY=... $0 send-campaign $draft"
}

cmd_send_campaign() {
  local draft="${1:-}"
  [[ -n "$draft" && -f "$draft" ]] || die "usage: $0 send-campaign <draft.json>"
  require_key
  local body
  if command -v jq >/dev/null 2>&1; then
    body="$(jq -c '{sender, listName, body, mediaUrls} + (if .timestamp then {timestamp: .timestamp} else {} end) + (if .name and (.name | type) == "string") then {name: .name} else {} end)' "$draft")"
  else
    die "jq is required for send-campaign"
  fi
  echo "POST /public/campaigns (LIVE SEND) ..."
  api POST /public/campaigns -d "$body" | (command -v jq >/dev/null && jq . || cat)
}

usage() {
  cat <<EOF
Clerk Chat HR campaign prep

  verify                         Test API key; list SMS inboxes
  import-csv <file.csv> [tag]    Batch-create contacts (default tag: HR-All-Staff-Dec2026)
  draft-campaign [draft.json]    Print campaign JSON without sending
  send-campaign <draft.json>     POST /public/campaigns (triggers send)

Environment:
  CLERK_CHAT_API_KEY             Required (Clerk → Settings → Data → API)
  CLERK_CHAT_API_BASE            Optional (default https://web-api.clerk.chat)
EOF
}

main() {
  local cmd="${1:-}"
  shift || true
  case "$cmd" in
    verify) cmd_verify ;;
    import-csv) cmd_import_csv "$@" ;;
    draft-campaign) cmd_draft_campaign "$@" ;;
    send-campaign) cmd_send_campaign "$@" ;;
    -h|--help|help|"") usage ;;
    *) die "unknown command: $cmd (try --help)" ;;
  esac
}

main "$@"