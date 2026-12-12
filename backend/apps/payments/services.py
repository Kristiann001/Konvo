import logging
from datetime import timedelta

from django.conf import settings
from django.db import transaction
from django.utils import timezone

from apps.wallet import services as wallet_services
from apps.wallet.models import LedgerEntry

from .models import TopUp

logger = logging.getLogger("konvo.payments")


def complete_topup(topup: TopUp, *, provider_ref: str = "", memo: str = "") -> bool:
    """Credit the wallet for a top-up. Idempotent — safe to call repeatedly.

    Returns True if this call performed the credit, False if already done.
    """
    with transaction.atomic():
        topup = TopUp.objects.select_for_update().get(pk=topup.pk)
        if topup.status == TopUp.Status.COMPLETED:
            return False
        if topup.status in (TopUp.Status.FAILED, TopUp.Status.EXPIRED):
            return False

        if provider_ref:
            topup.provider_ref = provider_ref
        wallet_services.credit(
            topup.user,
            topup.amount_minor,
            entry_type=LedgerEntry.EntryType.TOPUP,
            reference_type="topup",
            reference_id=topup.id,
            idempotency_key=f"topup:{topup.id}:credit",
            memo=memo or f"{topup.get_method_display()} top-up",
        )
        topup.status = TopUp.Status.COMPLETED
        topup.completed_at = timezone.now()
        topup.save(update_fields=["status", "completed_at", "provider_ref"])
        return True


def fail_topup(topup: TopUp, reason: str) -> None:
    topup.status = TopUp.Status.FAILED
    topup.failure_reason = reason[:500]
    topup.save(update_fields=["status", "failure_reason"])


def expire_stale_topups() -> int:
    """Mark pending top-ups older than the expiry window as expired."""
    cutoff = timezone.now() - timedelta(minutes=10)
    stale = TopUp.objects.filter(status=TopUp.Status.PENDING, created_at__lt=cutoff)
    count = 0
    for topup in stale:
        # Only expire M-Pesa ones the user never approved; card sessions may
        # still complete via webhook, so leave those to the PSP timeout.
        if topup.method == TopUp.Method.MPESA:
            topup.status = TopUp.Status.EXPIRED
            topup.save(update_fields=["status"])
            count += 1
    return count
