#!/usr/bin/env bash
# Offline test of scripts/send-notification.sh. A stand-in for `curl` records what
# it gets and answers like the service; no call leaves this computer. The secrets
# are made up here.
# Must stay portable to bash 3.2 and BSD tools.
# shellcheck disable=SC2016 # jq programs are literal
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/test-send-notification.XXXXXX")"
trap 'rm -rf "$work"' EXIT
passed=0
case_name=start

fail() {
    echo "TEST FAIL: ${case_name}: $*" >&2
    [ ! -s "$work/output" ] || sed 's/^/    output: /' "$work/output" >&2
    exit 1
}
pass() { passed=$((passed + 1)); }

mkdir -p "$work/bin" "$work/tmp"
real_jq="$(command -v jq)"
# Both stand-ins write down their arguments, which every user of a computer can
# read while the process runs.
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" >>"$CALLS/arguments"\nexec "%s" "$@"\n' "$real_jq" >"$work/bin/jq"
cat >"$work/bin/curl" <<'EOF'
#!/usr/bin/env bash
# Like the real one, it reads the URL and the body only from where it is told to,
# and writes the answer to the file after --output.
set -euo pipefail
printf '%s\n' "$@" >>"$CALLS/arguments"
[ "$1" = -q ] || { echo "fake curl: it would read ~/.curlrc" >&2; exit 64; }
url="" output="" body="" config=""
while [ "$#" -gt 0 ]; do
    case "$1" in
    --config) [ "$2" = - ] && config="$(cat)"; shift ;;
    --data-binary) [ "$2" = @/dev/fd/3 ] && body="$(cat <&3)"; shift ;;
    --output) output="$2"; shift ;;
    esac
    shift
done
case "$config" in 'url = "'*'"') url="${config#url = \"}" url="${url%\"}" ;; esac
case "$url" in
https://hooks.slack.com/*) service=slack answer=ok ;;
https://api.telegram.org/*) service=telegram answer='{"ok":true,"result":{}}' ;;
https://discord.com/*) service=discord answer='{"id":"1"}' ;;
https://api.pushover.net/*) service=pushover answer='{"status":1,"request":"r","receipt":"x"}' ;;
*) echo "fake curl: unexpected address" >&2; exit 64 ;;
esac
echo "$service" >>"$CALLS/services"
printf '%s' "$url" >"$CALLS/$service.url"
printf '%s' "$body" >"$CALLS/$service.body"
code=200
if [ "$service" = "${REFUSED_BY:-}" ]; then
    code="${REFUSED_CODE:-400}" answer="$REFUSED_ANSWER"
fi
if [ "$service" = "${UNREACHABLE:-}" ]; then exit 28; fi
printf '%s' "$answer" >"$output"
printf '%s' "$code"
EOF
chmod +x "$work/bin/jq" "$work/bin/curl"
export CALLS="$work/calls"

# Shorter than real ones, so that no secret scanner takes them for real.
slack_url=https://hooks.slack.com/services/T0AAAAAAA/B0BBBBBBB/slackslackslack
telegram_token=123456789:telegram_token-standin
telegram_chat=-1009876543210
discord_url=https://discord.com/api/webhooks/112233445566778899/discord_token-discord_token00000
app_token=pushoverapptokenpushoverapp000
user_token=pushoveruserpushoveruserpus000

# send [NAME=VALUE...] — one run with every secret set, in an empty environment.
send() {
    rm -rf "$CALLS"
    mkdir "$CALLS"
    : >"$CALLS/services"
    : >"$CALLS/arguments"
    status=0
    env -i PATH="$work/bin:$PATH" HOME="$work" TMPDIR="$work/tmp" CALLS="$CALLS" MESSAGE="It works." \
        SLACK_WEBHOOK_URL="$slack_url" DISCORD_WEBHOOK_URL="$discord_url" \
        TELEGRAM_BOT_TOKEN="$telegram_token" TELEGRAM_CHAT_ID="$telegram_chat" \
        PUSHOVER_APP_TOKEN="$app_token" PUSHOVER_USER_KEY="$user_token" \
        "$@" "$repo/scripts/send-notification.sh" >"$work/output" 2>&1 || status=$?
    # After every single case: no secret, whole or in part, in a log or an argument.
    local secret
    for secret in T0AAAAAAA B0BBBBBBB slackslack telegram_token 123456789 9876543210 \
        112233445566778899 discord_token pushoverapp pushoveruser; do
        ! grep -Fq -- "$secret" "$work/output" || fail "a secret is in the output"
        ! grep -Fq -- "$secret" "$CALLS/arguments" || fail "a secret is in the arguments of a process"
    done
    [ -z "$(ls -A "$work/tmp")" ] || fail "it left a file behind"
}

# went_to SERVICE... — the run ended well and called exactly these services.
went_to() {
    [ "$status" = 0 ] || fail "exit status $status"
    called "$@"
}
called() {
    [ "$(tr '\n' ' ' <"$CALLS/services")" = "${*:+$* }" ] || fail "called: $(tr '\n' ' ' <"$CALLS/services")"
}
says() { grep -Fq -- "$1" "$work/output" || fail "it does not say: $1"; }
# body SERVICE FILTER — a value of the request.
body() { "$real_jq" -r "$2" "$CALLS/$1.body"; }
is() { [ "$1" = "$2" ] || fail "got [$1], expected [$2]"; }

# ── Each service ─────────────────────────────────────────────────────

case_name="Slack"
send NOTIFICATION_CHANNEL=slack
went_to slack
is "$(cat "$CALLS/slack.url")" "$slack_url"
is "$(body slack 'tojson')" '{"text":"It works.","mrkdwn":false,"unfurl_links":false,"unfurl_media":false}'
says "Sent to slack."
pass

case_name="Telegram"
send NOTIFICATION_CHANNEL=telegram
went_to telegram
is "$(cat "$CALLS/telegram.url")" "https://api.telegram.org/bot$telegram_token/sendMessage"
is "$(body telegram 'tojson')" \
    "{\"chat_id\":\"$telegram_chat\",\"text\":\"It works.\",\"link_preview_options\":{\"is_disabled\":true}}"
pass

case_name="Discord"
send NOTIFICATION_CHANNEL=discord MESSAGE="It works"
went_to discord
is "$(cat "$CALLS/discord.url")" "$discord_url?wait=true"
is "$(body discord 'tojson')" '{"content":"It works","allowed_mentions":{"parse":[]},"flags":4}'
pass

for channel in none slack telegram discord; do
    case_name="an urgent text goes to Pushover first and then to the channel: $channel"
    send NOTIFICATION_CHANNEL="$channel" NOTIFICATION_PUSHOVER=true URGENT=true
    if [ "$channel" = none ]; then went_to pushover; else went_to pushover "$channel"; fi
    is "$(cat "$CALLS/pushover.url")" https://api.pushover.net/1/messages.json
    is "$(body pushover 'tojson')" "{\"token\":\"$app_token\",\"user\":\"$user_token\",\"message\":\"It works.\",\"priority\":2,\"retry\":300,\"expire\":10800}"
    case_name="another text does not go to Pushover: $channel"
    send NOTIFICATION_CHANNEL="$channel" NOTIFICATION_PUSHOVER=true
    if [ "$channel" = none ]; then went_to; else went_to "$channel"; fi
    pass
done

case_name="without Pushover an urgent text goes to the channel only"
send NOTIFICATION_CHANNEL=slack URGENT=true
went_to slack
pass

case_name="the limits of an emergency hold"
send NOTIFICATION_PUSHOVER=true URGENT=true
[ "$(body pushover '.retry >= 30 and .expire <= 10800 and .expire / .retry <= 50')" = true ] || fail "Pushover would refuse it"
pass

case_name="curl gets a time limit, tries again, and uses https only"
send NOTIFICATION_CHANNEL=slack
for argument in --max-time --retry --retry-connrefused --retry-max-time '=https'; do
    grep -Fxq -- "$argument" "$CALLS/arguments" || fail "missing: $argument"
done
pass

# ── Nothing to send, and wrong use ───────────────────────────────────

for message in '' ' ' $'\n\n'; do
    case_name="an empty text is not sent"
    send NOTIFICATION_CHANNEL=slack MESSAGE="$message"
    went_to
    says "nothing to send"
    pass
done

case_name="without a service nothing is sent"
send URGENT=true
went_to
says "No service is set up"
pass

for setting in NOTIFICATION_CHANNEL=email URGENT=yes NOTIFICATION_PUSHOVER=1; do
    case_name="wrong use is refused: $setting"
    send NOTIFICATION_CHANNEL=slack "$setting"
    is "$status" 2
    called
    pass
done

case_name="an argument is refused"
status=0
env -i PATH="$PATH" MESSAGE=x "$repo/scripts/send-notification.sh" text >"$work/output" 2>&1 || status=$?
is "$status" 2
pass

# ── Missing and wrong secrets ────────────────────────────────────────

while read -r channel name; do
    case_name="$name is missing"
    send NOTIFICATION_CHANNEL="$channel" "$name="
    went_to
    says "::warning"
    says "$name is not set"
    pass
done <<'EOF'
slack SLACK_WEBHOOK_URL
telegram TELEGRAM_BOT_TOKEN
telegram TELEGRAM_CHAT_ID
discord DISCORD_WEBHOOK_URL
EOF

case_name="both secrets are missing"
send NOTIFICATION_CHANNEL=telegram TELEGRAM_BOT_TOKEN= TELEGRAM_CHAT_ID=
went_to
says "TELEGRAM_BOT_TOKEN and TELEGRAM_CHAT_ID is not set"
pass

for name in PUSHOVER_APP_TOKEN PUSHOVER_USER_KEY; do
    case_name="$name is missing, and the channel still gets the text"
    send NOTIFICATION_CHANNEL=slack NOTIFICATION_PUSHOVER=true URGENT=true "$name="
    went_to slack
    says "$name is not set"
    pass
done

case_name="a missing channel secret does not stop an emergency"
send NOTIFICATION_CHANNEL=slack SLACK_WEBHOOK_URL= NOTIFICATION_PUSHOVER=true URGENT=true
went_to pushover
pass

case_name="a space or a line break around a stored secret does no harm"
send NOTIFICATION_CHANNEL=telegram TELEGRAM_BOT_TOKEN="$telegram_token"$'\n' TELEGRAM_CHAT_ID=" $telegram_chat"$'\r\n'
went_to telegram
is "$(cat "$CALLS/telegram.url")" "https://api.telegram.org/bot$telegram_token/sendMessage"
is "$(body telegram .chat_id)" "$telegram_chat"
pass

for chat in '@my channel' $'4242\n4343'; do
    case_name="a chat id of two parts is not joined to another one: $chat"
    send NOTIFICATION_CHANNEL=telegram TELEGRAM_CHAT_ID="$chat"
    is "$status" 1
    called
    says "TELEGRAM_CHAT_ID does not have the form of one"
    pass
done

while read -r channel name value; do
    case_name="a secret of another form goes nowhere: $value"
    send NOTIFICATION_CHANNEL="$channel" "$name=$value" NOTIFICATION_PUSHOVER=true URGENT=true
    is "$status" 1
    called pushover
    says "$name does not have the form of one"
    ! grep -Fq -- "$value" "$work/output" || fail "it prints the value"
    pass
done <<EOF
slack SLACK_WEBHOOK_URL https://evil.example/services/T0/B0/x
slack SLACK_WEBHOOK_URL https://hooks.slack.com.evil.example/services/T0/B0/x
slack SLACK_WEBHOOK_URL http://hooks.slack.com/services/T0/B0/x
slack SLACK_WEBHOOK_URL https://hooks.slack.com/x"
telegram TELEGRAM_BOT_TOKEN 1/../../@evil.example/x
discord DISCORD_WEBHOOK_URL https://discord.com/api/webhooks/1/x?thread_id=2
discord DISCORD_WEBHOOK_URL https://discord.example/api/webhooks/1/x
EOF

for name in TELEGRAM_CHAT_ID PUSHOVER_APP_TOKEN PUSHOVER_USER_KEY; do
    case_name="a webhook address stored as $name is not sent"
    send NOTIFICATION_CHANNEL=telegram "$name=$slack_url" NOTIFICATION_PUSHOVER=true URGENT=true
    is "$status" 1
    if [ "$name" = TELEGRAM_CHAT_ID ]; then called pushover; else called telegram; fi
    says "$name does not have the form of one"
    pass
done

for chat in 4242 @acme_alerts; do
    case_name="a chat id of another documented form is sent: $chat"
    send NOTIFICATION_CHANNEL=telegram TELEGRAM_CHAT_ID="$chat"
    went_to telegram
    is "$(body telegram .chat_id)" "$chat"
    pass
done

# ── A refused message ────────────────────────────────────────────────

# SERVICE|CODE|ANSWER|REASON — only the reason is printed. The new id of a
# Telegram group is a value that the guide stores as a secret.
refusals() {
    echo 'slack|403|invalid_token|invalid_token'
    echo 'slack|200|no_service|no_service'
    echo 'slack|502|<html>Bad Gateway</html>|no reason given'
    echo 'telegram|400|{"ok":false,"error_code":400,"description":"Bad Request: chat not found"}|Bad Request: chat not found'
    echo 'telegram|400|{"ok":false,"error_code":400,"description":"Bad Request: group chat was upgraded to a supergroup chat","parameters":{"migrate_to_chat_id":-1002233445566}}|Bad Request: group chat was upgraded to a supergroup chat'
    echo 'telegram|200|{"ok":false,"description":"no"}|no'
    echo 'telegram|400|{"ok":false,"description":{"id":-1002233445566}}|no reason given'
    echo 'telegram|502|<html>Bad Gateway</html>|no reason given'
    echo 'discord|404|{"message": "Unknown Webhook", "code": 10015}|Unknown Webhook'
    echo 'discord|204||no reason given'
    echo 'pushover|400|{"token":"invalid","errors":["application token is invalid"],"status":0}|application token is invalid'
    echo 'pushover|200|{"status":0}|no reason given'
}
while IFS='|' read -r service code answer reason; do
    case_name="$service refuses with $code: $answer"
    channel="$service" other=pushover
    if [ "$service" = pushover ]; then channel=slack other=slack; fi
    send NOTIFICATION_CHANNEL="$channel" NOTIFICATION_PUSHOVER=true URGENT=true \
        REFUSED_BY="$service" REFUSED_CODE="$code" REFUSED_ANSWER="$answer"
    is "$status" 1
    called pushover "$channel"
    grep -Fxq -- "::error title=send-notification::$service refused the message (HTTP $code): $reason" "$work/output" ||
        fail "it does not give exactly this reason: $reason"
    says "Sent to $other."
    pass
done < <(refusals)

case_name="a service that cannot be reached is a failure"
send NOTIFICATION_CHANNEL=slack UNREACHABLE=slack NOTIFICATION_PUSHOVER=true URGENT=true
is "$status" 1
called pushover slack
says "slack could not be reached (curl exit status 28)"
pass

# The function `send` looks for the secrets in the output.
while IFS='|' read -r service reason; do
    case_name="an answer that repeats a secret is printed without it: $service"
    channel="$service"
    case "$service" in
    slack) answer="$reason" ;;
    telegram) answer="{\"description\":\"$reason\"}" ;;
    discord) answer="{\"message\":\"$reason\"}" ;;
    pushover) channel=none answer="{\"errors\":[\"$reason\"]}" ;;
    esac
    send NOTIFICATION_CHANNEL="$channel" NOTIFICATION_PUSHOVER=true URGENT=true REFUSED_BY="$service" REFUSED_ANSWER="$answer"
    is "$status" 1
    says "refused the message (HTTP 400): bad "
    says "***"
    pass
done <<EOF
slack|bad T0AAAAAAA B0BBBBBBB slackslackslack
telegram|bad $telegram_token for $telegram_chat
telegram|bad https:\\/\\/api.telegram.org\\/bot$telegram_token\\/sendMessage
telegram|bad /bot123456789%3Atelegram_token-standin/sendMessage
discord|bad $discord_url?wait=true
discord|bad token discord_token-discord_token00000 of 112233445566778899
pushover|bad $app_token and $user_token
pushover|bad $(printf '%290s' '')$app_token
EOF

case_name="an answer cannot add a line to the log"
send NOTIFICATION_CHANNEL=telegram REFUSED_BY=telegram REFUSED_ANSWER='{"description":"no\n::add-mask::x\r::error::y"}'
is "$status" 1
says "no ::add-mask::x ::error::y"
is "$(wc -l <"$work/output" | tr -d ' ')" 1
pass

# ── The text is data ─────────────────────────────────────────────────

hostile='<!channel> <@U123> @here @owner &amp; <https://evil.example|site> *b* _i_ `c` ~s~ [label](https://evil.example)'
case_name="Slack: no mention, no false label, no format"
send NOTIFICATION_CHANNEL=slack MESSAGE="$hostile"
went_to slack
is "$(body slack .text)" '&lt;!channel&gt; &lt;＠U123&gt; ＠here ＠owner &amp;amp; &lt;https://evil.example|site&gt; *b* _i_ `c` ~s~ [label](https://evil.example)'
is "$(body slack .mrkdwn)" false
pass

case_name="Telegram and Pushover: no mention, and no format is asked for"
send NOTIFICATION_CHANNEL=telegram MESSAGE="$hostile <b>x</b>" NOTIFICATION_PUSHOVER=true URGENT=true
went_to pushover telegram
is "$(body telegram .text)" "$(tr -d '\n' <<<"${hostile//@/＠} <b>x</b>")"
is "$(body pushover .message)" "$(body telegram .text)"
is "$(body telegram 'has("parse_mode") or has("entities")')" false
is "$(body pushover 'has("html") or has("monospace")')" false
pass

case_name="Discord: no mention, no false label, no format"
send NOTIFICATION_CHANNEL=discord MESSAGE="$hostile"
went_to discord
is "$(body discord .content)" '\<\!channel\> \<＠U123\> ＠here ＠owner \&amp\; \<https\:\/\/evil\.example\|site\> \*b\* \_i\_ \`c\` \~s\~ \[label\]\(https\:\/\/evil\.example\)'
send NOTIFICATION_CHANNEL=discord MESSAGE=$'# a\n- b\n> c\n1. d\n||e|| <#1> <t:0> \\*f*\nSee https://github.com/acme/site_a/actions/runs/1?x=1&y=2#z now'
is "$(body discord .content)" '\# a
\- b
\> c
1\. d
\|\|e\|\| \<\#1\> \<t\:0\> \\\*f\*
See https://github.com/acme/site_a/actions/runs/1?x=1&y=2#z now'
pass

for channel in slack telegram; do
    case_name="control, invisible and direction-changing characters are taken out: $channel"
    send NOTIFICATION_CHANNEL="$channel" MESSAGE=$'a\x1b[31mb\tc\rd\xe2\x80\xaee\xe2\x80\x8bf\xe2\x81\xa6g\xe2\x80\xa8h\nsecond line'
    went_to "$channel"
    is "$(body "$channel" .text)" 'a [31mb c d e f g h
second line'
    pass
done

case_name="a text is not a program"
send NOTIFICATION_CHANNEL=telegram MESSAGE="\$(touch $work/pwned) \`touch $work/pwned\` \"; touch $work/pwned; \" \\(1+1)"
went_to telegram
[ ! -e "$work/pwned" ] || fail "the text was executed"
is "$(body telegram .text)" "\$(touch $work/pwned) \`touch $work/pwned\` \"; touch $work/pwned; \" \\(1+1)"
pass

# ── Texts that are too long ──────────────────────────────────────────

# units SERVICE FIELD — the length in UTF-16 units.
units() { body "$1" "$2 | explode | map(if . > 65535 then 2 else 1 end) | add"; }
repeat() { "$real_jq" -n -r --arg text "$1" --argjson times "$2" '[range($times) | $text] | join("")'; }

while read -r channel service field limit; do
    case_name="a text of exactly the limit is not cut: $service"
    send NOTIFICATION_CHANNEL="$channel" NOTIFICATION_PUSHOVER=true URGENT=true MESSAGE="$(repeat a "$limit")"
    is "$(units "$service" "$field")" "$limit"
    ! grep -Fq cut "$CALLS/$service.body" || fail "it was cut"
    case_name="a longer text is cut: $service"
    for sign in a '&' 😀 '*'; do
        send NOTIFICATION_CHANNEL="$channel" NOTIFICATION_PUSHOVER=true URGENT=true MESSAGE="start $(repeat "$sign" 9000)"
        [ "$status" = 0 ] || fail "exit status $status"
        length="$(units "$service" "$field")"
        [ "$length" -le "$limit" ] || fail "$sign: $length is more than $limit"
        [ "$length" -gt "$((limit * 4 / 5))" ] || fail "$sign: only $length of $limit are used"
        grep -Eq '^start .*… \\?\(cut\\?\)$' <<<"$(body "$service" "$field")" || fail "$sign: the cut is not visible, or it broke a sign"
    done
    pass
done <<'EOF'
slack slack .text 4000
telegram telegram .text 4096
discord discord .content 2000
none pushover .message 1024
EOF

echo "send-notification tests OK: $passed checks"
