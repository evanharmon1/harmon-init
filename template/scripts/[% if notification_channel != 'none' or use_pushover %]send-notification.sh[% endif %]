#!/usr/bin/env bash
# send-notification.sh — send one short plain text to the chat channel of this
# repository, and an urgent one to Pushover as well.
#
# It takes no arguments. Everything comes from the environment, so a workflow can
# hand over any text through `env`:
#
#   MESSAGE                the text; when it is empty there is nothing to send
#   URGENT                 "true" also sends it to Pushover, as an emergency, and
#                          there first
#   NOTIFICATION_CHANNEL   none (default), slack, telegram or discord
#   NOTIFICATION_PUSHOVER  "true" where this repository uses Pushover
#
#   slack     SLACK_WEBHOOK_URL
#   telegram  TELEGRAM_BOT_TOKEN and TELEGRAM_CHAT_ID
#   discord   DISCORD_WEBHOOK_URL
#   pushover  PUSHOVER_APP_TOKEN and PUSHOVER_USER_KEY
#
# Exit status: 0 when the text was sent, when there was nothing to send, or when a
# secret is missing (a warning names it); 1 when a service refused the text or a
# secret has a wrong form, after the other service was tried; 2 for wrong use.
#
# The text is data. In no service can it mention anybody or change the format; it
# is cut when it is too long. A service may still turn an address in it into a
# link. No secret is ever printed or put into the arguments of a process: curl
# reads the URL from stdin and the body from file descriptor 3, and jq reads the
# environment. Set it up with docs/guides/notifications.md.
#
# Must stay portable to bash 3.2 and BSD tools.
set -euo pipefail

say() { echo "::$1 title=send-notification::$2" >&2; }
wrong_use() {
    say error "$*"
    exit 2
}

[ "$#" = 0 ] || wrong_use "it takes no arguments; see the comment at its top"
channel="${NOTIFICATION_CHANNEL:-none}"
case "$channel" in none | slack | telegram | discord) ;; *) wrong_use "NOTIFICATION_CHANNEL must be none, slack, telegram or discord" ;; esac
case "${URGENT:-false}" in true | false) ;; *) wrong_use "URGENT must be true or false" ;; esac
case "${NOTIFICATION_PUSHOVER:-false}" in true | false) ;; *) wrong_use "NOTIFICATION_PUSHOVER must be true or false" ;; esac

# The emergency first, so that a channel that hangs cannot take its time.
services=""
if [ "${URGENT:-false}" = true ] && [ "${NOTIFICATION_PUSHOVER:-false}" = true ]; then
    services="pushover"
fi
[ "$channel" = none ] || services="$services $channel"
case "${MESSAGE:-}" in *[![:space:]]*) ;; *)
    echo "There is nothing to send."
    exit 0
    ;;
esac
if [ -z "$services" ]; then
    echo "No service is set up for this message."
    exit 0
fi

work="$(mktemp -d "${TMPDIR:-/tmp}/send-notification.XXXXXX")"
trap 'rm -rf "$work"' EXIT

# A secret that was stored with a line break at its end still works. A space or a
# line break inside a value stays, so that the check of its form refuses it.
secrets="SLACK_WEBHOOK_URL TELEGRAM_BOT_TOKEN TELEGRAM_CHAT_ID DISCORD_WEBHOOK_URL PUSHOVER_APP_TOKEN PUSHOVER_USER_KEY"
for name in $secrets; do
    value="${!name:-}"
    value="${value#"${value%%[![:space:]]*}"}"
    export "${name?}"
    printf -v "$name" '%s' "${value%"${value##*[![:space:]]}"}"
done

# body SERVICE — the request for SERVICE. Lengths are counted in UTF-16 units,
# the largest of the possible counts, and after the text was made harmless.
body() {
    jq -n -c --arg service "$1" '
        def units: explode | map(if . > 65535 then 2 else 1 end) | add // 0;
        def fit($max; encode):
            if length <= $max and (encode | units) <= $max then encode
            else .[:$max] | until((. + "… (cut)" | encode | units) <= $max; .[:(length * 9 / 10 | floor)])
                | . + "… (cut)" | encode
            end;
        # Control, invisible and direction-changing characters become spaces. An
        # @ becomes a full-width one, which no service takes for a mention.
        def plain: .[:20000] | split("\n") | map(gsub("[\\p{C}\\p{Zl}\\p{Zp}]"; " ")) | join("\n") | gsub("@"; "\uff20");
        def slack: gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;");
        # A backslash before every sign, except in a plain address.
        def discord: [match("[^ \n]+|[ \n]+"; "g").string
            | if test("^https?://[A-Za-z0-9._:/?#=&%+-]+$") then .
                else gsub("(?<sign>[!-/:-@\\[-`{-~])"; "\\" + .sign) end] | join("");

        ($ENV.MESSAGE | plain) as $text
        | if $service == "slack" then
            {text: ($text | fit(4000; slack)), mrkdwn: false, unfurl_links: false, unfurl_media: false}
        elif $service == "telegram" then
            {chat_id: $ENV.TELEGRAM_CHAT_ID, text: ($text | fit(4096; .)), link_preview_options: {is_disabled: true}}
        elif $service == "discord" then
            # flags 4 leaves out the previews of links.
            {content: ($text | fit(2000; discord)), allowed_mentions: {parse: []}, flags: 4}
        else
            # An emergency: again every 5 minutes for 3 hours, or until a person
            # confirms it. Pushover allows 50 repeats and 3 hours at most.
            {token: $ENV.PUSHOVER_APP_TOKEN, user: $ENV.PUSHOVER_USER_KEY, message: ($text | fit(1024; .)),
                priority: 2, retry: 300, expire: 10800}
        end'
}

# answer FILTER — why the service refused the text, in one line: only what FILTER
# takes from its answer, because the rest may hold a value that is not stored as a
# secret yet, like the new id of a Telegram group. No secret is in it, neither whole
# nor a part of it, because an answer may repeat the URL in another form.
answer() {
    # shellcheck disable=SC2086 # a list of names
    jq -R -s -r "[try ($1) catch empty | strings][0] // \"\""'
        | reduce ($ARGS.positional[] | $ENV[.] // "" | (., (split("[/:]"; null)[] | select(length > 7))) | select(. != "")) as $secret
            (.; split($secret) | join("***"))
        | gsub("[\\p{C}\\p{Zl}\\p{Zp}]"; " ") | .[:300] | if test("[^ ]") then . else "no reason given" end
    ' --args $secrets <"$work/answer"
}

# deliver SERVICE — fails when SERVICE did not take the text.
deliver() {
    local service="$1" needed form url="" accepted reason name missing="" request code status=0
    case "$service" in
    slack)
        needed="SLACK_WEBHOOK_URL"
        url="$SLACK_WEBHOOK_URL"
        accepted='. == "ok"'
        # Slack answers with a word like invalid_token, not with JSON.
        reason='rtrimstr("\n") | select(test("^[A-Za-z0-9_ .,-]{1,100}$"))'
        ;;
    telegram)
        needed="TELEGRAM_BOT_TOKEN TELEGRAM_CHAT_ID"
        url="https://api.telegram.org/bot$TELEGRAM_BOT_TOKEN/sendMessage"
        accepted='.ok == true'
        reason='fromjson | .description'
        ;;
    discord)
        needed="DISCORD_WEBHOOK_URL"
        # Without wait, Discord does not report every message that it dropped.
        url="$DISCORD_WEBHOOK_URL?wait=true"
        accepted='has("id")'
        reason='fromjson | .message'
        ;;
    pushover)
        needed="PUSHOVER_APP_TOKEN PUSHOVER_USER_KEY"
        url="https://api.pushover.net/1/messages.json"
        accepted='.status == 1'
        reason='fromjson | .errors | join(", ")'
        ;;
    esac

    for name in $needed; do
        [ -n "${!name}" ] || missing="$missing${missing:+ and }$name"
    done
    if [ -n "$missing" ]; then
        say warning "nothing was sent to $service, because $missing is not set"
        return 0
    fi
    # The form also makes sure that the secret goes to its own service only.
    for name in $needed; do
        case "$name" in
        SLACK_WEBHOOK_URL) form='^https://hooks\.slack(-gov)?\.com/[A-Za-z0-9/_-]+$' ;;
        TELEGRAM_BOT_TOKEN) form='^[0-9]+:[A-Za-z0-9_-]+$' ;;
        TELEGRAM_CHAT_ID) form='^(-?[0-9]+|@[A-Za-z0-9_]+)$' ;;
        DISCORD_WEBHOOK_URL) form='^https://((ptb|canary)\.)?discord(app)?\.com/api/(v[0-9]+/)?webhooks/[0-9]+/[A-Za-z0-9_-]+$' ;;
        PUSHOVER_APP_TOKEN | PUSHOVER_USER_KEY) form='^[A-Za-z0-9]{30}$' ;;
        esac
        if ! [[ "${!name}" =~ $form ]]; then
            say error "nothing was sent to $service, because $name does not have the form of one"
            return 1
        fi
    done
    request="$(body "$service")" || {
        say error "nothing was sent to $service, because the text could not be prepared"
        return 1
    }

    # curl repeats what may pass later: a timeout, a refused connection, 408, 429 and
    # most 5xx. The service may have taken the message before a timeout, so it can
    # arrive more than once. That is better than an emergency that never arrives.
    : >"$work/answer"
    code="$(curl -q --silent --config - --proto '=https' --header 'Content-Type: application/json' \
        --data-binary @/dev/fd/3 --output "$work/answer" --write-out '%{http_code}' \
        --max-time 20 --retry 2 --retry-connrefused --retry-delay 5 --retry-max-time 60 \
        3< <(printf '%s' "$request") < <(printf 'url = "%s"\n' "$url"))" || status=$?
    if [ "$status" != 0 ]; then
        say error "$service could not be reached (curl exit status $status)"
        return 1
    fi
    if [ "$code" != 200 ] ||
        ! jq -R -s -e ". as \$raw | (try fromjson catch (\$raw | rtrimstr(\"\n\"))) | $accepted" "$work/answer" >/dev/null 2>&1; then
        say error "$service refused the message (HTTP $code): $(answer "$reason")"
        return 1
    fi
    echo "Sent to $service."
}

failed=0
for service in $services; do
    deliver "$service" || failed=1
done
exit "$failed"
