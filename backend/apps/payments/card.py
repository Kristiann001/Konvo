"""Card payments via a PSP (Flutterwave/Paystack/Stripe — TBD).

Implement create_checkout() and verify_webhook() once the PSP is chosen.
See docs/05-integrations.md §2.
"""

from django.conf import settings


class CardError(Exception):
    pass


def create_checkout(*, topup_id: str, amount_minor: int, currency: str, email: str, redirect_url: str) -> dict:
    """Create a hosted checkout session.

    Returns {"checkout_url": ..., "client_secret": ...} depending on PSP.
    """
    if not settings.CARD_PSP_SECRET_KEY:
        raise CardError("Card payments not configured")
    raise NotImplementedError("Wire up the chosen PSP here")


def verify_webhook_signature(payload: bytes, signature_header: str) -> bool:
    if not settings.CARD_PSP_WEBHOOK_SECRET:
        return False
    raise NotImplementedError("Implement PSP signature verification")
