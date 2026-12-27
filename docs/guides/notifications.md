# Notifications

When an unattended run starts to fail on the default branch, and when nothing
that is watched fails any more, a short message goes to this repository's chat
channel. With Pushover, a failure that is marked as urgent goes there too. The
details stay in the rolling GitHub issue; see
[Failed-run report](../architecture/ci-cd.md#failed-run-report).

This repository's channel (`notification_channel`): **telegram**. Pushover for
emergencies (`use_pushover`): **off**. harmon-init is the template itself, so change
`.dogfood-answers.yml` and the workflow together.

## What is sent

One message for each of the two moments, and none for a repeated failure. It
names the repository, the branch, the workflows and the failed jobs, and links the
issue and the runs. **From a private repository, too, these names and links leave
GitHub** and are stored by the service.

Without a channel, only the start of an urgent failure is sent, to Pushover. Nothing is
sent there when it recovers.

- **Names are plain data.** They cannot mention a person or a channel and cannot
  change the format. An `@` is shown as `＠` for this reason. Invisible characters
  are taken out, and a text that is too long is cut.
- **A service may turn a name into a link.** If a job is called `evil.example`, a
  chat can show it as a link to that address. The sender cannot prevent this
  everywhere, so open the run through the `Details` link.
- **A missing secret is no failure.** The run warns, names the secret and ends green.
- **A refused message is a failure.** The sender tries up to three times. Then the job
  "Report Failed Runs" fails, after the issue was written and the other service was
  tried. That message is not sent again later.
- **A message can arrive more than once**, also an emergency: when a service answers too
  late, the sender tries again, although the message may have arrived.

## Mark a workflow as urgent

No workflow is urgent until you mark it. It takes effect only with Pushover on.
Write `# urgent` behind the name in the `workflows:` list of
`.github/workflows/report-failed-runs.yml`:

```yaml
    workflows:
      - "Build & Validate" # urgent
```

When a marked workflow starts to fail, Pushover gets the message in addition to the
channel. It repeats every 5 minutes for 3 hours, or until a person acknowledges it
in the Pushover app. An emergency can also name workflows without the mark that
started to fail at the same time. Every other message goes only to the channel. Mark
only what cannot wait: an alarm that comes often is soon ignored.
`task test:report-failed-runs` fails for a mark that is written in another way.

Before you switch Pushover off, take the `# urgent` marks out of the list, because the
update keeps them, and `task test:report-failed-runs` fails for a mark without Pushover.

## Store a secret

Pipe the value on stdin, so that it is in no argument and not in the history of your
shell.

- **Personal account:** GitHub has no Actions secrets for a whole account, as far as
  its documentation shows. Store each secret in each repository:

  ```sh
  op read "op://<vault>/<item>/<field>" | task secret:set:gh NAME=TELEGRAM_BOT_TOKEN REPO=evanharmon1/harmon-init
  ```

- **Organization:** store it once and name the repositories that may use it. `gh` also
  stores an empty value, so the check keeps a failed read from replacing a working
  secret with nothing:

  ```sh
  (value="$(op read "op://<vault>/<item>/<field>")" && [ -n "$value" ] &&
    printf '%s' "$value" | gh secret set SLACK_WEBHOOK_URL --org <organization> --repos <repository>,<repository>)
  ```

  `--repos` sets the whole list, so name all repositories each time. On GitHub Free, a
  private repository cannot read the secrets of its organization. Give it secrets of
  its own, as for a personal account. A repository's own secret wins over one of the
  organization with the same name.

**Everybody who can push to this repository can use these secrets**, as with every
Actions secret: a workflow can be started by hand from any branch, and then the
workflow file comes from that branch.

**After you switch the channel or replace a value**, remove the old webhook or token at
the service, because it may still work: a report that was started before the switch still
sends to the old channel. But a webhook, a bot or an organization's secret can serve
several repositories. Before you delete such a secret, or remove the webhook or token,
make sure that no other repository still uses it: a repository without its secret sends
nothing, and its runs stay green.

## Send a test message

In the Actions tab, open **Report Failed Runs** and choose **Run workflow**. With
Pushover on, tick the box to test the emergency as well; it repeats until you
acknowledge it. The test uses the same step and the same secrets as a real message.
It says that it is a test, and it does not touch the issue. Send it from the
default branch.

## Slack

Secret: `SLACK_WEBHOOK_URL`.

1. Open [api.slack.com/apps](https://api.slack.com/apps?new_app=1) and create an app
   in your workspace.
2. Under **Incoming Webhooks**, switch on **Activate Incoming Webhooks**.
3. Choose **Add New Webhook to Workspace**, pick the channel and authorize it. For a
   private channel you must be a member of it.
4. Copy the URL and store it. Slack calls it a secret: whoever has it can write to the
   channel.

**Replace it:** add a new webhook, store its URL, send a test message, and then
remove the old one from the app. Slack's pages do not describe a replacement, so
check that the old one is gone from the list.

**Free plan:** 10 apps, 90 days of visible messages, and messages are deleted after
one year.

Sources: [incoming webhooks](https://docs.slack.dev/messaging/sending-messages-using-incoming-webhooks),
[formatting](https://docs.slack.dev/messaging/formatting-message-text),
[limits of the free plan](https://slack.com/help/articles/115002422943-Usage-limits-for-free-workspaces).

## Telegram

Secrets: `TELEGRAM_BOT_TOKEN` and `TELEGRAM_CHAT_ID`.

1. Write `/newbot` to [@BotFather](https://t.me/BotFather) and store the token that it
   gives you. Whoever has the token controls the bot.
2. For yourself, open a chat with the bot and press **Start**. For a group, add the
   bot to it and write `/start@<name of the bot>` there.
3. Read the chat id within 24 hours. The command asks for the token and shows nothing
   while you paste it:

   ```sh
   (printf 'Token: ' >&2; read -rs token; printf 'url = "https://api.telegram.org/bot%s/getUpdates"\n' "$token") |
     curl -q --silent --config - | jq '.result[].message.chat | select(. != null) | {id, title, username}'
   ```

4. Store the id, with its minus sign if it has one.

When a group becomes a supergroup, its id changes and Telegram refuses the old one.
Read the new id and store it.

**Replace the token:** write `/revoke` to BotFather. It ends the old token and gives a new
one; Telegram's pages do not describe this step. Store the new one at once for every
repository that uses the bot, and send a test message. Then give the old token to the
command above: when it shows chats or nothing at all, the old token still works, so repeat
`/revoke` for the right bot.

**Limits:** Telegram takes no money for normal messages of a bot. A bot can send one
message a second to a chat and 20 a minute to a group.

Sources: [Bot API](https://core.telegram.org/bots/api),
[bot features](https://core.telegram.org/bots/features),
[limits](https://core.telegram.org/bots/faq).

## Discord

Secret: `DISCORD_WEBHOOK_URL`.

1. You need the permission **Manage Webhooks** on the server.
2. Open **Server Settings → Integrations → Webhooks** and create a webhook for the
   channel.
3. Copy its URL and store it. It holds a token: whoever has the URL can write to the
   channel and delete the webhook.

**Replace it:** create a new webhook, store its URL, send a test message and delete the
old one.

**Limits:** 2,000 characters in a message, and at most 15 webhooks (Discord's error
list does not say so, but this is probably for each channel). Not verified, because
Discord's help pages could not be read: how many messages a minute are allowed,
how long messages are kept, and whether webhooks are free in every case. No page that
was read names a price. After the first real message, check that names with special
characters look right.

Sources: [webhooks](https://docs.discord.com/developers/resources/webhook),
[messages](https://docs.discord.com/developers/resources/message),
[error codes](https://docs.discord.com/developers/topics/opcodes-and-status-codes),
[server integrations](https://support.discord.com/hc/en-us/articles/360045093012-Server-Integrations-Page).

## Pushover

Secrets: `PUSHOVER_APP_TOKEN` and `PUSHOVER_USER_KEY`.

1. Create an account at [pushover.net](https://pushover.net), and install the app on
   each device that should ring.
2. [Create an application](https://pushover.net/apps/build) and store its token as
   `PUSHOVER_APP_TOKEN`.
3. Store the user key from your dashboard as `PUSHOVER_USER_KEY`. To reach several
   people, create a [group](https://pushover.net/groups/build) and store its key
   instead. The first person who acknowledges a message stops it for all.

**Replace the application token:** create a new application, store its token, send a test
message and delete the old application. The user or group key does not change with it, and
Pushover's public pages describe no way to replace one, except that a new group has a new
key.

**Cost:** after 30 days of trial, 4.99 USD once for each platform (iOS, Android,
desktop) and person. People cannot share an account or a license. For companies,
Pushover offers the team plan at 5 USD for each person and month.

**Limits:** 10,000 messages a month are free for an account and 25,000 for a team. All
applications of the account share them, and a message to a group counts once for each
person.

Sources: [API](https://pushover.net/api), [prices](https://pushover.net/pricing),
[teams](https://pushover.net/teams),
[licenses](https://support.pushover.net/i34-purchasing-pushover-on-behalf-of-other-users).

Prices and limits on this page were read on 2026-12-27.

## Send another message from a workflow

`scripts/send-notification.sh` sends any text. Its settings and exit statuses are in
the comment at its top. Give it only the secrets of the services that it uses, and
the text through `env`, never inside `run`:

```yaml
      - name: Send the message
        env:
          MESSAGE: ${{ steps.build.outputs.summary }}
          URGENT: "false"
          NOTIFICATION_CHANNEL: telegram
          TELEGRAM_BOT_TOKEN: ${{ secrets.TELEGRAM_BOT_TOKEN }}
          TELEGRAM_CHAT_ID: ${{ secrets.TELEGRAM_CHAT_ID }}
        run: ./scripts/send-notification.sh
```

For an urgent text, set `URGENT` to `"true"`, `NOTIFICATION_PUSHOVER` to `"true"`, and
add the two Pushover secrets.
