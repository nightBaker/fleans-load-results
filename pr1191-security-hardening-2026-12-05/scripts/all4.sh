#!/usr/bin/env bash
cd /tmp/lt
i=0
for l in new base base new new base base new; do i=$((i+1)); bash onetask-round.sh $l o$i; done
echo ALL4_DONE
