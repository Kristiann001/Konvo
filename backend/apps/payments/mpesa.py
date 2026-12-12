"""M-Pesa Daraja (Safaricom) integration — STK Push.

Docs: https://developer.safaricom.co.ke/APIs/BusinessToCustomer
"""

import base64
import logging
from datetime import datetime

import requests
from django.conf import settings
from django.core.cache import cache

logger = logging.getLogger("konvo.mpesa")

BASE_URLS = {
    "sandbox": "https://sandbox.safaricom.co.ke",
    "production": "https://api.safaricom.co.ke",
}

_token_cache_key = "mpesa:access_token"


class MpesaError(Exception):
    pass


def _base_url() -> str:
    return BASE_URLS.get(settings.MPESA_ENV, BASE_URLS["sandbox"])


def _auth_token() -> str:
    token = cache.get(_token_cache_key)
    if token:
        return token
    resp = requests.get(
        f"{_base_url()}/oauth/v1/generate",
        params={"grant_type": "client_credentials"},
        auth=(settings.MPESA_CONSUMER_KEY, settings.MPESA_CONSUMER_SECRET),
        timeout=15,
    )
    resp.raise_for_status()
    token = resp.json()["access_token"]
    cache.set(_token_cache_key, token, timeout=3500)  # tokens live ~1h
    return token


def stk_push(*, phone_e164: str, amount_kes: int, account_ref: str, desc: str) -> dict:
    """Initiate an STK push. Returns Daraja response incl. CheckoutRequestID."""
    if not all(
        [settings.MPESA_CONSUMER_KEY, settings.MPESA_PASSKEY, settings.MPESA_SHORTCODE]
    ):
        raise MpesaError("M-Pesa credentials not configured")

    timestamp = datetime.now().strftime("%Y%m%d%H%M%S")
    password = base64.b64encode(
        f"{settings.MPESA_SHORTCODE}{settings.MPESA_PASSKEY}{timestamp}".encode()
    ).decode()

    # PartyA must be MSISDN without + (e.g. 2547...), 254 prefix assumed for M-Pesa.
    party_a = "".join(ch for ch in phone_e164 if ch.isdigit())
    if party_a.startswith("0"):
        party_a = "254" + party_a[1:]

    payload = {
        "BusinessShortCode": settings.MPESA_SHORTCODE,
        "Password": password,
        "Timestamp": timestamp,
        "TransactionType": "CustomerPayBillOnline",
        "Amount": amount_kes,
        "PartyA": party_a,
        "PartyB": settings.MPESA_SHORTCODE,
        "PhoneNumber": party_a,
        "CallBackURL": settings.MPESA_CALLBACK_URL,
        "AccountReference": account_ref[:12],
        "TransactionDesc": desc[:13],
    }
    resp = requests.post(
        f"{_base_url()}/mpesa/stkpush/v1/processrequest",
        json=payload,
        headers={"Authorization": f"Bearer {_auth_token()}"},
        timeout=30,
    )
    data = resp.json()
    if str(data.get("ResponseCode")) != "0":
        raise MpesaError(data.get("errorMessage") or data.get("ResponseDescription") or "STK push failed")
    return data


def stk_query(checkout_request_id: str) -> dict:
    """Fallback status check when the callback is delayed/lost."""
    timestamp = datetime.now().strftime("%Y%m%d%H%M%S")
    password = base64.b64encode(
        f"{settings.MPESA_SHORTCODE}{settings.MPESA_PASSKEY}{timestamp}".encode()
    ).decode()
    resp = requests.post(
        f"{_base_url()}/mpesa/stkpushquery/v1/query",
        json={
            "BusinessShortCode": settings.MPESA_SHORTCODE,
            "Password": password,
            "Timestamp": timestamp,
            "CheckoutRequestID": checkout_request_id,
        },
        headers={"Authorization": f"Bearer {_auth_token()}"},
        timeout=30,
    )
    resp.raise_for_status()
    return resp.json()
