# Channel Setup Guide
I use this guide when I need to wire messaging channels into the gateway quickly and safely.
I keep it practical: credentials, config location, and working test commands.
## First Checks
Before touching channel config, I verify:
- Gateway service is up
- Outbound network access exists
- I know who owns each platform account
Quick commands:
```bash
openclaw config validate
openclaw gateway status --require-rpc
```
If the gateway is not running, start it with `openclaw gateway run`.
## Where Configuration Goes
Run `openclaw onboard` for first-time setup, then `openclaw channels add` for guided channel configuration.
OpenClaw reads JSON5 from the active path reported by `openclaw config file`, normally `~/.openclaw/openclaw.json`.
I store secrets in env vars or secret references, not committed JSON5.
## Generic Config Pattern
Merge channel settings into the existing config instead of replacing unrelated settings.
```json5
{
  channels: {
    telegram: {
      enabled: true,
      botToken: "${TELEGRAM_BOT_TOKEN}",
      defaultTo: "${TELEGRAM_CHAT_ID}",
    },
    discord: {
      enabled: false,
    },
  },
}
```
## WhatsApp
The built-in WhatsApp flow links an account through QR pairing.
Run:
```bash
openclaw channels login --channel whatsapp
```
Then restrict who can message the bot through `channels.whatsapp.allowFrom` in the active config.
Example:
```json5
{
  channels: {
    whatsapp: {
      enabled: true,
      allowFrom: ["+15555550123"],
    },
  },
}
```
Practical tips:
- Persist OpenClaw state on durable storage
- Expect occasional re-pairing
- Run `openclaw channels status --probe` after setup
## Telegram
Telegram is fast to set up and reliable for bot notifications.
Credentials I need:
- Bot token from BotFather
- Chat ID for each destination
How I collect them:
1. Create bot in BotFather with `/newbot`
2. Save token securely
3. Send a message to bot or group
4. Retrieve chat ID
Gateway config area:
- `channels.telegram`
Example:
```json5
{
  channels: {
    telegram: {
      enabled: true,
      botToken: "${TELEGRAM_BOT_TOKEN}",
      defaultTo: "${TELEGRAM_CHAT_ID}",
      dmPolicy: "pairing",
    },
  },
}
```
Practical tips:
- Confirm bot is added to target groups
- Validate both direct and group sends
- Keep a one line API test handy
Validation command:
```bash
curl "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/getMe"
```
## Discord
Discord setup usually fails on permissions, not tokens.
Credentials I need:
- Bot application
- Bot token
- Server ID
- Channel ID
- Required intents and permissions
Gateway config area:
- `channels.discord`
Example:
```json5
{
  channels: {
    discord: {
      enabled: true,
      token: "${DISCORD_BOT_TOKEN}",
      defaultTo: "${DISCORD_CHANNEL_ID}",
      groupPolicy: "allowlist",
    },
  },
}
```
Practical tips:
- Enable only intents you need
- Verify bot role can send messages in target channel
- Use IDs, names can be ambiguous
## Slack
Slack needs OAuth config plus signing verification for inbound events.
Credentials I need:
- Slack app, often from manifest
- Bot token `xoxb-...`
- Signing secret
- Channel IDs for routing
Gateway config area:
- `channels.slack`
Example:
```json5
{
  channels: {
    slack: {
      enabled: true,
      mode: "socket",
      botToken: "${SLACK_BOT_TOKEN}",
      appToken: "${SLACK_APP_TOKEN}",
      signingSecret: "${SLACK_SIGNING_SECRET}",
      defaultTo: "${SLACK_CHANNEL_ID}",
    },
  },
}
```
Practical tips:
- Start with least privilege scopes
- Reinstall app after scope updates
- Verify signature logic before enabling events
## Secrets and Rotation
I never commit live secrets.
I use:
- Environment variables in the Gateway process environment
- Secret manager injection
- The trusted global `~/.openclaw/.env` file with mode `600`

Keep channel credentials and runtime controls out of a workspace `.env`; use trusted sources instead. See [Safe environment variables and secrets](secrets.md) for trusted locations and config references.

Template for the trusted global file:
```bash
TELEGRAM_BOT_TOKEN=...
TELEGRAM_CHAT_ID=...
DISCORD_BOT_TOKEN=...
DISCORD_GUILD_ID=...
DISCORD_CHANNEL_ID=...
SLACK_BOT_TOKEN=...
SLACK_APP_TOKEN=...
SLACK_SIGNING_SECRET=...
SLACK_CHANNEL_ID=...
```
## Quick Validation Matrix
After setup I test:
- Outbound send success
- Inbound event reception, if used
- Routing to at least two targets
- Error logging quality
## Useful Test Commands
Telegram send:
```bash
curl -X POST "https://api.telegram.org/bot${TELEGRAM_BOT_TOKEN}/sendMessage" \
  -d chat_id="${TELEGRAM_CHAT_ID}" \
  -d text="channel test"
```
Slack send:
```bash
curl -X POST "https://slack.com/api/chat.postMessage" \
  -H "Authorization: Bearer ${SLACK_BOT_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{"channel":"'"${SLACK_CHANNEL_ID}"'","text":"channel test"}'
```
Discord send:
```bash
curl -X POST "https://discord.com/api/v10/channels/${DISCORD_CHANNEL_ID}/messages" \
  -H "Authorization: Bot ${DISCORD_BOT_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{"content":"channel test"}'
```
## Troubleshooting Shortlist
WhatsApp:
- Wrong webhook verification token
- Invalid phone number ID or token scope
Telegram:
- Wrong bot token
- Wrong chat ID
- Bot missing from group
Discord:
- Missing permissions
- Wrong channel ID
- Intents not enabled
Slack:
- Missing scopes
- Signature validation failure
- App not reinstalled after changes
## Final Advice
I keep setup simple, test early, and document every credential source.
That gives me reliable channels with fewer surprises during production use.
