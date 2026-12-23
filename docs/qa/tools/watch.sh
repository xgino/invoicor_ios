#!/bin/bash
# Reacts to marker requests from the app: s2 → Pro after 5 s; s4 → freeze the server 25 s.
HERE="$(cd "$(dirname "$0")" && pwd)"
API=/Users/gin/GitHub/Gin/invoicor_api/API
LOG=/tmp/invoicor_api_8001.log
PIDS() { pgrep -f "manage.py runserver 127.0.0.1:8001" | tr "\n" " "; }
settier() { (cd $API && TIER=$1 ../venv/bin/python manage.py shell < $HERE/set_tier.py >/dev/null 2>&1); echo "$(date +%T) tier=$1" >> /tmp/invoicor_qa_watch.log; }
tail -n0 -F $LOG | while read -r line; do
  case "$line" in
    *marker=s2*) (sleep 5; settier pro) & ;;
    *marker=s4*) echo "$(date +%T) freeze" >> /tmp/invoicor_qa_watch.log; (sleep 0.5; kill -STOP $(PIDS); sleep 25; kill -CONT $(PIDS); echo "$(date +%T) thaw" >> /tmp/invoicor_qa_watch.log) & ;;
  esac
done
