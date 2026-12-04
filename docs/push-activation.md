# Push rollout
Keep PUSH_ENABLED=false until the SQL installation and preview are verified.
Generate VAPID keys locally in scripts/push-runtime using npm ci --ignore-scripts and npx --no-install web-push generate-vapid-keys --json. Never paste the private key into chat, source, logs or VITE variables.
Store the public key as repository variable PUSH_VAPID_PUBLIC_KEY. Store the private key only in a protected server environment for a future live workflow.
Configure push-preview environment with branch restriction dorneda-v2 and PUSH_SUPABASE_KEY secret. The preview workflow never sends. Install sql/push-install-reviewed.sql only after approval.
The first supported push category is attendance. Other categories are not yet implemented. Real delivery remains disabled until a separately reviewed live workflow and device test are available.
