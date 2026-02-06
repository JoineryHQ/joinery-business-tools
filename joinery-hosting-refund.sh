#!/bin/bash

fatal() {
  >&2 echo "$1"
  >&2 echo "See help: $(basename $0) --help"
  exit 1;
}

usage() {
  echo "Usage: $0 [monthly_fee] [original_MM.DD] [new_MM.DD] [optional_year]"
  echo
  echo "  monthly_fee        Example: 74.45"
  echo "  original_MM.DD     Stripe's next billing date (e.g. 4.10 for April 10)"
  echo "  new_MM.DD          New payment date (e.g. 3.25 for March 25)"
  echo "  optional_year      Defaults to current year if omitted"
  echo
  echo "Example:"
  echo "  $0 74.45 4.10 3.25 2024"
  exit $1
}

validateInput() {
  # Require at least 3 args
  if (( $# < 3 )); then
    fatal "Error: missing required arguments"
  fi

  local fee="$1"
  local orig="$2"
  local new="$3"
  local year="$4"

  # Fee must be a number (integer or float)
  if ! [[ "$fee" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
    fatal "Error: monthly_fee must be a number (float) (e.g. 74.45)"
  fi

  # Validate MM.DD format for original and new dates
  for val in "$orig" "$new"; do
    if ! [[ "$val" =~ ^([1-9]|1[0-2])\.([1-9]|[12][0-9]|3[01])$ ]]; then
      fatal "Error: original_MM.DD and new_MM.DD dates must be in MM.DD format (e.g. 4.10 = \"April 10\")"
    fi
  done

  # Year is optional, but if provided, must be 4 digits
  if [[ -n "$year" && ! "$year" =~ ^[0-9]{4}$ ]]; then
    fatal "Error: optional_year must be a 4-digit integer (e.g. 2024)"
  fi
}

printOutput() {
  # Initial output
  echo "Old subscription:"
  echo "  Scheduled to renew on $ORIG_DATE_FMT for \$$MONTHLY_FEE (would cover $ORIG_DATE_FMT -> $ORIG_COVERAGE_END)"
  echo
  echo "New subscription:"
  echo "  Paid on $NEW_DATE_FMT for \$$MONTHLY_FEE (covers $NEW_DATE_FMT -> $NEW_COVERAGE_END)"
  echo

  # Define label lines
  label1="Last paid billing period: $PERIOD_START -> $PERIOD_END"
  label2="Overlap with new billing period: $NEW_DATE_FMT -> $ORIG_DATE_FMT"
  label3="Prorated daily rate:"
  label4="Refund: $OVERLAP_DAYS x $DAILY_RATE_FMT"

  # Find max label width
  maxlen=0
  for label in "$label1" "$label2" "$label3" "$label4"; do
    [[ ${#label} -gt $maxlen ]] && maxlen=${#label}
  done

  # Print aligned output
  printf "%-${maxlen}s = %s days\n" "$label1" "$DAYS_IN_PERIOD"
  printf "%-${maxlen}s = %s days\n" "$label2" "$OVERLAP_DAYS"
  printf "%-${maxlen}s = \$%.4f/day\n" "$label3" "$DAILY_RATE"
  printf "%-${maxlen}s = \$%.2f\n" "$label4" "$REFUND"
}

# --help or -h support
if [[ "$1" == "--help" || "$1" == "-h" ]]; then
  usage 0
fi

validateInput "$@"

MONTHLY_FEE="$1"
ORIG_RAW="$2"
NEW_RAW="$3"
YEAR="${4:-$(date +%Y)}"

if [[ -z "$MONTHLY_FEE" || -z "$ORIG_RAW" || -z "$NEW_RAW" ]]; then
  usage 1
fi

# Parse original date
ORIG_MONTH=${ORIG_RAW%.*}
ORIG_DAY=${ORIG_RAW#*.}
ORIG_DATE="$YEAR-$(printf "%02d" "$ORIG_MONTH")-$(printf "%02d" "$ORIG_DAY")"
ORIG_DATE_FMT=$(date -d "$ORIG_DATE" "+%b %-d")

# Parse new date
NEW_MONTH=${NEW_RAW%.*}
NEW_DAY=${NEW_RAW#*.}
NEW_DATE="$YEAR-$(printf "%02d" "$NEW_MONTH")-$(printf "%02d" "$NEW_DAY")"
NEW_DATE_FMT=$(date -d "$NEW_DATE" "+%b %-d")

# Calculate billing period start and end (1 month before original date, to day before original date)
PERIOD_START=$(date -d "$ORIG_DATE -1 month" +%F)
PERIOD_END=$(date -d "$ORIG_DATE -1 day" +%F)

# Days in billing period = difference between PERIOD_START and PERIOD_END
DAYS_IN_PERIOD=$(( ( $(date -d "$PERIOD_END" +%s) - $(date -d "$PERIOD_START" +%s) ) / 86400 + 1 ))

# Overlap days = difference between ORIG_DATE and NEW_DATE
OVERLAP_DAYS=$(( ( $(date -d "$ORIG_DATE" +%s) - $(date -d "$NEW_DATE" +%s) ) / 86400 ))

if (( OVERLAP_DAYS <= 0 )); then
  echo "No overlap — no refund."
  exit 0
fi

# Calculate daily rate and refund
DAILY_RATE=$(echo "$MONTHLY_FEE / $DAYS_IN_PERIOD" | bc -l)
REFUND_RAW=$(echo "$DAILY_RATE * $OVERLAP_DAYS" | bc -l)
REFUND=$(printf "%.2f" "$REFUND_RAW")
DAILY_RATE_FMT=$(printf "%.4f" "$DAILY_RATE")

# Calculate coverage end dates
ORIG_COVERAGE_END=$(date -d "$ORIG_DATE +$((DAYS_IN_PERIOD - 1)) days" '+%b %-d')
NEW_COVERAGE_END=$(date -d "$NEW_DATE +$((DAYS_IN_PERIOD - 1)) days" '+%b %-d')

printOutput;
