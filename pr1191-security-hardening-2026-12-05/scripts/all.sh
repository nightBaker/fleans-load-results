#!/usr/bin/env bash
export LIN_RATES="30 45 60 75" ONE_RATES="50 100 150"
cd /tmp/lt
for r in r1 r2; do for l in base new; do bash run-round.sh $l $r; done; done
echo ALL_DONE
