import math

from django.conf import settings
from django.db import transaction
from django.utils import timezone

from apps.rates.services import resolve_rate
from apps.wallet import services as wallet_services
from apps.wallet.models import LedgerEntry

from .models import CallSession
from .providers import get_adapter, get_provider
from .providers.base import ProviderError, ProviderNotConfigured


class CallError(Exception):
    def __init__(self, code: str, message: str, http_status: int = 400):
        self.code = code
        self.message = message
        self.http_status = http_status
        super().__init__(message)


def normalize_destination(raw: str) -> str:
    """Validate and normalize a Kenyan destination to E.164."""
    digits = "".join(ch for ch in raw if ch.isdigit())
    if raw.strip().startswith("+"):
        e164 = "+" + digits
    elif digits.startswith("254"):
        e164 = "+" + digits
    elif digits.startswith("0") and len(digits) == 10:
        e164 = "+254" + digits[1:]
    else:
        raise CallError("invalid_destination", "Enter a valid Kenyan number", 422)
    if not e164.startswith("+254"):
        raise CallError("invalid_destination", "Konvo currently supports calls to Kenya (+254) only", 422)
    return e164


def quote_for(user, to_e164: str) -> dict:
    rate = resolve_rate(to_e164)
    if rate is None:
        raise CallError("no_rate", "No rate for this destination", 404)
    balance = wallet_services.balance_of(user)
    max_minutes = balance // rate.retail_rate_minor if rate.retail_rate_minor else 0
    return {
        "rate_minor_per_min": rate.retail_rate_minor,
        "balance_minor": balance,
        "max_duration_seconds": max_minutes * 60,
    }


def initiate_call(user, to_raw: str) -> CallSession:
    to_e164 = normalize_destination(to_raw)
    quote = quote_for(user, to_e164)

    if quote["balance_minor"] < settings.MIN_BALANCE_TO_DIAL_MINOR:
        raise CallError(
            "insufficient_balance",
            "Top up your wallet to make calls",
            402,
        )
    if quote["max_duration_seconds"] < 60:
        raise CallError(
            "insufficient_balance",
            "Balance too low for even one minute",
            402,
        )

    provider = get_provider()
    adapter = get_adapter(provider)

    max_seconds = min(quote["max_duration_seconds"], settings.MAX_CALL_SECONDS)

    try:
        provider_call = adapter.initiate_call(to_e164, max_seconds)
    except ProviderNotConfigured as exc:
        raise CallError("provider_not_configured", str(exc), 503) from exc
    except ProviderError as exc:
        raise CallError("provider_error", str(exc), 503) from exc

    session = CallSession.objects.create(
        user=user,
        to_number=to_e164,
        provider=provider,
        provider_call_id=provider_call.provider_call_id,
        status=CallSession.Status.INITIATED,
        rate_snapshot_minor=quote["rate_minor_per_min"],
    )
    # session_info (SDP answer / SIP creds) is returned to the client via the view
    session._provider_session_info = provider_call.session_info
    return session


def bill_session(session: CallSession, duration_seconds: int, end_reason: str = "") -> CallSession:
    """Compute charge and debit wallet. Idempotent via ledger key."""
    if session.billed_minor is not None:
        return session  # already billed

    # per_started_minute: any started minute bills a full minute (telco convention)
    minutes = max(1, math.ceil(duration_seconds / 60))
    amount = minutes * session.rate_snapshot_minor

    with transaction.atomic():
        session = CallSession.objects.select_for_update().get(pk=session.pk)
        if session.billed_minor is not None:
            return session
        wallet_services.debit(
            session.user,
            amount,
            entry_type=LedgerEntry.EntryType.CALL_CHARGE,
            reference_type="call",
            reference_id=session.id,
            idempotency_key=f"call:{session.id}:charge",
            memo=f"Call to {session.to_number} ({duration_seconds}s)",
            allow_negative=True,  # provider already delivered the call; never lose the charge
        )
        session.status = CallSession.Status.ENDED
        session.ended_at = timezone.now()
        session.duration_seconds = duration_seconds
        session.billed_minor = amount
        session.end_reason = end_reason
        session.save()
    return session


def mark_failed(session: CallSession, reason: str) -> CallSession:
    session.status = CallSession.Status.FAILED
    session.end_reason = reason
    session.ended_at = timezone.now()
    session.save(update_fields=["status", "end_reason", "ended_at"])
    return session
