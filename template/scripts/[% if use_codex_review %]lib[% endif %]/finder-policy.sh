# shellcheck shell=bash
# finder-policy.sh — how codex-review.sh picks its model and reasoning effort
# when it is given --finder or --policy. A cut-down copy of harmon-devkit's
# library of the same name; keep the shared functions in step with it.
#
# Order, highest first:
#   1. an explicit --model / --reasoning;
#   2. the --policy file — the JSON `devflow-policy.mjs resolve --registry …
#      --json` prints. Its `finder_models.<stage>[]` entry for this finder
#      names the model (`cli_model`) and the effort;
#   3. the script's own default, where nothing above names a value.
#
# The caller resolves the policy file, so the caller owns the rule about which
# revision it is resolved from. This file only reads it.
#
# finder_policy_resolve reads these globals:
#   fp_policy_file      the --policy path, or empty
#   fp_stage            challenge | review
#   fp_slug             the finder slug this run fills
#   fp_explicit_model   the --model value, or empty
#   fp_explicit_effort  the --reasoning value, or empty
#   fp_default_model    the script's default model
#   fp_default_effort   the script's default effort
# and sets: fp_model fp_model_source fp_effort fp_effort_source
# A refusal prints why and exits 2, before any model call.

fp_fail() {
    echo "--policy: $*" >&2
    exit 2
}

# Read this finder's entry from the policy file. Every value that can reach a
# command line or stderr is checked here.
finder_policy_lookup() {
    local file="$1" stage="$2" slug="$3" entry rejected
    [ -f "$file" ] && [ -r "$file" ] || fp_fail "$file is not a readable file"
    command -v jq >/dev/null 2>&1 || fp_fail "jq is required to read $file"
    # -s so that an empty file, or two documents in one file, do not pass.
    jq -es 'length == 1 and (.[0] | type) == "object"' "$file" >/dev/null 2>&1 ||
        fp_fail "$file is not a JSON policy projection"
    # The reader prints its JSON even when it rejects the policy. This prints
    # nothing, or a refusal holding its first error without control characters.
    rejected="$(jq -r '
      if has("cross_validation") | not then empty else .cross_validation
      | if type != "object" then error("type")
        elif has("errors") | not then empty else .errors
        | if type != "array" then error("type") elif length == 0 then empty
          else "was rejected by the policy reader: " + (.[0] | tostring | explode
            | map(if . < 32 or (. >= 127 and . < 160) then 32 else . end) | implode)
          end end end' "$file" 2>/dev/null)" ||
        fp_fail "$file is not a resolved policy: its cross_validation is malformed"
    [ -z "$rejected" ] || fp_fail "$file $rejected"
    if jq -e '.policy_schema_version == 3' "$file" >/dev/null; then
        fp_fail "$file is a schema v3 policy, which this script cannot read yet — drop --policy and pass --model/--reasoning"
    fi
    jq -e '.finder_models | type == "object"' "$file" >/dev/null ||
        fp_fail "$file is not a resolved policy: it has no finder_models — resolve it with --registry"
    entry="$(jq -c --arg stage "$stage" --arg slug "$slug" \
        '[(.finder_models[$stage] // [])[] | select(.finder == $slug)] | if length == 1 then .[0] else empty end' "$file")" ||
        fp_fail "could not read finder_models from $file"
    [ -n "$entry" ] || fp_fail "$file does not list the finder '$slug' for the $stage stage"
    # Checked in jq: a shell variable drops NUL and trailing line breaks.
    jq -e '
      def text: type == "string" and (explode | all(. >= 32 and (. < 127 or . >= 160)));
      def text_or_null: . == null or (text and length > 0);
      (.cli_model | text_or_null) and (.model | text_or_null) and (.tier | text_or_null) and
      (.effort | text_or_null) and (.requested_effort | text_or_null) and
      (.model_source | text) and (.effort_source | text)' <<<"$entry" >/dev/null ||
        fp_fail "$file has a malformed finder_models entry for '$slug'"
    fp_policy_cli_model="$(jq -r '.cli_model // ""' <<<"$entry")"
    fp_policy_model="$(jq -r '.model // ""' <<<"$entry")"
    fp_policy_tier="$(jq -r '.tier // ""' <<<"$entry")"
    fp_policy_model_source="$(jq -r '.model_source' <<<"$entry")"
    fp_policy_effort="$(jq -r '.effort // ""' <<<"$entry")"
    fp_policy_requested_effort="$(jq -r '.requested_effort // ""' <<<"$entry")"
    fp_policy_effort_source="$(jq -r '.effort_source' <<<"$entry")"
    if [ -n "$fp_policy_cli_model" ] && ! [[ "$fp_policy_cli_model" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        fp_fail "$file resolves an invalid model name for '$slug': $fp_policy_cli_model"
    fi
    # The same levels --reasoning accepts.
    case "$fp_policy_effort" in
    '' | low | medium | high | xhigh | max | ultra) ;;
    *) fp_fail "$file resolves an invalid effort for '$slug': $fp_policy_effort" ;;
    esac
}

finder_policy_resolve() {
    fp_policy_cli_model='' fp_policy_model='' fp_policy_tier='' fp_policy_model_source=''
    fp_policy_effort='' fp_policy_requested_effort='' fp_policy_effort_source=''
    [ -z "$fp_policy_file" ] || finder_policy_lookup "$fp_policy_file" "$fp_stage" "$fp_slug"

    if [ -n "$fp_explicit_model" ]; then
        fp_model="$fp_explicit_model"
        fp_model_source="explicit --model"
        if [ -n "$fp_policy_cli_model" ] && [ "$fp_policy_cli_model" != "$fp_explicit_model" ]; then
            fp_model_source="$fp_model_source; overrides policy-resolved $fp_policy_cli_model ($fp_policy_model_source)"
        fi
    elif [ -n "$fp_policy_cli_model" ]; then
        fp_model="$fp_policy_cli_model"
        fp_model_source="policy: $fp_policy_model_source → $fp_policy_model ($fp_policy_tier)"
    elif [ -n "$fp_policy_file" ]; then
        fp_model="$fp_default_model"
        fp_model_source="default — the policy resolves no CLI model for $fp_slug ($fp_policy_model_source)"
    else
        fp_model="$fp_default_model"
        fp_model_source="default — no --policy given"
    fi

    if [ -n "$fp_explicit_effort" ]; then
        fp_effort="$fp_explicit_effort"
        fp_effort_source="explicit --reasoning"
        if [ -n "$fp_policy_effort" ] && [ "$fp_policy_effort" != "$fp_explicit_effort" ]; then
            fp_effort_source="$fp_effort_source; overrides policy-resolved $fp_policy_effort ($fp_policy_effort_source)"
        fi
    elif [ -n "$fp_policy_effort" ]; then
        fp_effort="$fp_policy_effort"
        fp_effort_source="policy: $fp_policy_effort_source"
    elif [ -n "$fp_policy_requested_effort" ]; then
        fp_effort="$fp_default_effort"
        fp_effort_source="default — policy effort $fp_policy_requested_effort ($fp_policy_effort_source) is not a level of this finder's harness"
    elif [ -n "$fp_policy_file" ]; then
        fp_effort="$fp_default_effort"
        fp_effort_source="default — the policy names no effort for $fp_slug"
    else
        fp_effort="$fp_default_effort"
        fp_effort_source="default — no --policy given"
    fi
}
