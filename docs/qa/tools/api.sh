#!/bin/bash
# QA tools for testing the iOS app against a LOCAL Invoicor API (never production).
# Start the API:  cd ~/GitHub/Gin/invoicor_api/API && ../venv/bin/python manage.py runserver 127.0.0.1:8001 >> /tmp/invoicor_api_8001.log 2>&1
#   (8000 is often taken by another project; then set AppConfig.useLocalAPI = true and port 8001, Debug only, and put it back.)
# Test users (password Test1234!), from invoicor_api/API:  ../venv/bin/python manage.py shell < <this folder>/<script>.py
#   seed_limit_users.py   test+sim20..25: Free 3/3, Starter 9/10, 10/10, 10/50 (temporary limit), 30/10, Pro 50/50
#   seed_update_users.py  test+sim30/34/36: an existing customer as 1.6.6 left them (update test); activates the local onboarding
#   set_tier.py           TIER=pro … : change test+sim22's plan (fake "the purchase arrived")
#   flow_mark.py          adds " [API]" to the first onboarding title (restart the server: the answer is cached 1 h)
#   watch.sh              fakes server answers on cue: app request with ?marker=s2 → Pro after 5 s; ?marker=s4 → server frozen 25 s
# Simulator builds must be SIGNED (no CODE_SIGNING_ALLOWED=NO), or the keychain fails and login says "Session expired".
# Never run `simctl keychain reset` on iOS 27 simulators (the keychain breaks until a reboot). One device session at a time.
#
# Usage of this script:
#   api.sh flow-off   → onboarding inactive (app gets 404), restarts server to clear the cache
#   api.sh flow-on    → onboarding active again, restarts server
#   api.sh freeze     → server stops answering (requests hang)
#   api.sh thaw       → server answers again
HERE="$(cd "$(dirname "$0")" && pwd)"
API=/Users/gin/GitHub/Gin/invoicor_api/API
pids() { pgrep -f "manage.py runserver 127.0.0.1:8001" | tr "\n" " "; }
restart() { kill $(pids) 2>/dev/null; sleep 1; cd $API && (nohup ../venv/bin/python manage.py runserver 127.0.0.1:8001 >> /tmp/invoicor_api_8001.log 2>&1 &); sleep 4; }
case "$1" in
  flow-off) cd $API && ../venv/bin/python manage.py shell < $HERE/flow_off.py 2>&1 | tail -1; restart ;;
  flow-on)  cd $API && ../venv/bin/python manage.py shell < $HERE/flow_on.py 2>&1 | tail -1; restart ;;
  freeze)   kill -STOP $(pids); echo frozen ;;
  thaw)     kill -CONT $(pids); echo thawed ;;
esac
curl -s -m 3 -o /dev/null -w "flow answer: %{http_code}\n" "http://localhost:8001/api/accounts/onboarding/flow/?session_id=$(uuidgen)&app_version=1.7.0" || echo "flow answer: no answer (frozen)"
