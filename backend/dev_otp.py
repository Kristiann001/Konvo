#!/usr/bin/env python
"""Dev helper: print pending OTP codes from Redis.

OTP codes are only logged in DEBUG mode and expire after 5 minutes.
Run after requesting a code in the app:

    cd backend && .venv/bin/python dev_otp.py
"""

import os
import sys

import django

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault("DJANGO_SETTINGS_MODULE", "config.settings")
django.setup()

import redis
from django.conf import settings


def main():
    url = settings.REDIS_URL
    # redis://host:port/db → parse simply
    host_port_db = url.replace("redis://", "").split("/")
    host_port = host_port_db[0]
    db = int(host_port_db[1]) if len(host_port_db) > 1 else 0
    host, _, port = host_port.partition(":")

    r = redis.Redis(host=host or "127.0.0.1", port=int(port or 6379), db=db)
    found = False
    # django-redis stores keys with a prefix like ":1:" — scan broadly.
    for key in r.scan_iter("*otp*"):
        key_str = key.decode()
        if key_str.endswith(":attempts"):
            continue
        ttl = r.ttl(key)
        if 0 < ttl:
            raw = r.get(key)
            try:
                import pickle

                value = pickle.loads(raw)
            except Exception:
                value = raw.decode(errors="replace")
            print(f"{key_str} = {value}  (expires in {ttl}s)")
            found = True
    if not found:
        print("No pending OTPs — request a code in the app first (codes expire in 5 min).")


if __name__ == "__main__":
    main()
