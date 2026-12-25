# shellcheck shell=bash
# finder-policy.sh — how codex-review.sh picks its model and reasoning effort
# when it is given --finder or --policy. A cut-down copy of harmon-devkit's
# library of the same name; keep the shared functions in step with it.
#
# Order, highest first:
#   1. an explicit --model / --reasoning;
#   2. the --policy file — the JSON `devflow-policy.mjs resolve --registry …
#      --json` prints. Its `finder_models.<stage>[]` entry for this finder
#      names the model (`cli_model`) and the effort. An entry whose `harness`
#      names a tool other than Codex is refused;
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
    printf '%s\n' "--policy: $*" >&2
    exit 2
}

# Read this finder's entry from the policy file. One jq call reads the file, so
# what is checked is what is used. It prints one refusal line, or the seven
# values, one per line, and then "ok".
finder_policy_lookup() {
    local file="$1" stage="$2" slug="$3" out
    [ -f "$file" ] && [ -r "$file" ] || fp_fail "$file is not a readable file"
    command -v jq >/dev/null 2>&1 || fp_fail "jq is required to read $file"
    # Only printable ASCII may reach a command line or stderr. -s so that an
    # empty file, or two documents in one file, do not pass.
    out="$(jq -ers --arg stage "$stage" --arg slug "$slug" --arg quoted "'$slug'" '
      def plain: . >= 32 and . <= 126;
      def text: type == "string" and all(explode[]; plain);
      def text_or_null: . == null or (text and length > 0);
      if length != 1 or (.[0] | type) != "object" then "is not a JSON policy projection"
      else .[0]
      | (if has("cross_validation") then .cross_validation else {} end) as $cv
      | if ($cv | type) != "object" or ($cv | has("errors") and (.errors | type) != "array")
        then "is not a resolved policy: its cross_validation is malformed"
        elif ($cv | .errors | length) > 0
        then "was rejected by the policy reader: "
          + ($cv | .errors[0] | tostring | explode | map(if plain then . else 32 end) | implode)
        elif .policy_schema_version == 3 then "is a schema v3 policy, which this script cannot read yet — drop --policy and pass --model/--reasoning"
        elif (.finder_models | type) != "object" then "is not a resolved policy: it has no finder_models — resolve it with --registry"
        else [.finder_models[$stage] | arrays | .[] | select(.finder == $slug)]
        | if length != 1 then "does not list the finder " + $quoted + " for the " + $stage + " stage"
          elif .[0].harness | . != null and . != "codex-cli"
          then "gives the finder " + $quoted + " to another tool, and this script runs only codex-cli"
            + (.[0].harness | if text and length > 0 then ": it names " + . else "" end)
          elif .[0] | ([.cli_model, .model, .tier, .effort, .requested_effort] | all(text_or_null))
              and ([.model_source, .effort_source] | all(text))
          then (.[0] | .cli_model, .model, .tier, .model_source, .effort, .requested_effort, .effort_source
            | . // ""), "ok"
          else "has a malformed finder_models entry for " + $quoted
          end
        end end' "$file" 2>/dev/null)" || fp_fail "$file is not a JSON policy projection"
    [[ "$out" == *$'\n'ok ]] || fp_fail "$file $out"
    {
        IFS= read -r fp_policy_cli_model
        IFS= read -r fp_policy_model
        IFS= read -r fp_policy_tier
        IFS= read -r fp_policy_model_source
        IFS= read -r fp_policy_effort
        IFS= read -r fp_policy_requested_effort
        IFS= read -r fp_policy_effort_source
    } <<<"$out"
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
