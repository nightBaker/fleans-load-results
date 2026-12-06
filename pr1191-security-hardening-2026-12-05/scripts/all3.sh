#!/usr/bin/env bash
export LIN_RATES="30 45 60 75" ONE_RATES="50 100 150"
cd /tmp/lt
while ! grep -q ALL_DONE all.log; do sleep 5; done
for l in new base; do bash run-round.sh $l r3; done
echo ALL3_DONE
