#!/usr/bin/env bash
cd /tmp/lt
i=0
for l in base iso3 iso3 base; do i=$((i+1)); bash iso-round2.sh $l f$i; done
echo FINAL_DONE
