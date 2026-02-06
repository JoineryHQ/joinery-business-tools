#!/bin/bash

# Usage: ./calculate-refund.sh [monthly_fee] [original_day] [new_day (optional)] [days_in_paid_month (optional)]

MONTHLY_FEE="$1"
ORIGINAL_DAY="$2"
NEW_DAY="${3:-$(date +%-d)}"
DAYS_IN_PAID_MONTH="$4"

if [[ -z "$MONTHLY_FEE" || -z "$ORIGINAL_DAY" ]]; then
  echo "Usage: $0 [monthly_fee] [original_day] [new_day (optional)] [days_in_paid_month (optional)]"
  exit 1
fi

# If days in paid month not provided, assume prior month
if [[ -z "$DAYS_IN_PAID_MONTH" ]]; then
  PREV_MONTH=$(date -d "$(date +%Y-%m-15) -1 month" +%m)
  YEAR=$(date -d "$(date +%Y-%m-15) -1 month" +%Y)
  #DAYS_IN_PAID_MONTH=$(cal "$PREV_MONTH" "$YEAR" | awk 'NF {DAYS = $NF}; END {print DAYS}')
  DAYS_IN_PAID_MONTH=$(date -d "$YEAR-$PREV_MONTH-01 +1 month -1 day" +%d)
fi

# Compute overlap days
if (( ORIGINAL_DAY > NEW_DAY )); then
  OVERLAP_DAYS=$(( ORIGINAL_DAY - NEW_DAY ))
else
  OVERLAP_DAYS=$(( DAYS_IN_PAID_MONTH - NEW_DAY + ORIGINAL_DAY ))
fi
if (( OVERLAP_DAYS <= 0 )); then
  echo "No overlap — no refund."
  exit 0
fi

if [[ "$ORIGINAL_DAY" -eq 1 ]]; then
  LAST_DAY=$DAYS_IN_PAID_MONTH
  echo "LAST_DAY=DAYS_IN_PAID_MONTH: $DAYS_IN_PAID_MONTH";
else
  LAST_DAY=$((ORIGINAL_DAY - 1))
  echo "LAST_DAY=((ORIGINAL_DAY: $ORIGINAL_DAY - 1))";
fi

# Calculate daily rate
DAILY_RATE=$(echo "scale=4; $MONTHLY_FEE / $DAYS_IN_PAID_MONTH" | bc)

# Calculate refund
#REFUND=$(echo "scale=2; $DAILY_RATE * $OVERLAP_DAYS" | bc)
REFUND=$(echo "$DAILY_RATE * $OVERLAP_DAYS" | bc | awk '{printf "%.2f", $1}')

# Output
echo "Old subscription:"
echo "  Paid on day $ORIGINAL_DAY for \$$MONTHLY_FEE (covers day $ORIGINAL_DAY → day $LAST_DAY)"
echo
echo "New subscription:"
echo "  Paid on day $NEW_DAY for \$$MONTHLY_FEE"
echo
echo "Overlap period: day $NEW_DAY → day $LAST_DAY = $OVERLAP_DAYS days"
echo "Daily rate: \$$DAILY_RATE/day (based on $DAYS_IN_PAID_MONTH days)"
echo "Refund: $OVERLAP_DAYS × \$$DAILY_RATE = \$$REFUND"
