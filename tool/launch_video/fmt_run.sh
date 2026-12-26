#!/bin/sh
# usage: fmt_run.sh X   -> renders the check stills and the contact sheet
X=$1
OUT=$(ONLY=auto node tool/launch_video/formats.mjs $X 2>&1 | tee /dev/stderr | grep '^check times')
TIMES=$(echo "$OUT" | python -E -c "import sys,json;d=json.loads(sys.stdin.read().split('check times ')[1]);print(d['total'],','.join(str(x) for x in d['stills']))")
TOTAL=${TIMES%% *}; LIST=${TIMES#* }
python -E tool/launch_video/fmt_sheet.py $X $TOTAL $LIST docs/launch-video/renders/v2/formats/check/$X.jpg
