import uuid

from django.conf import settings
from django.db import IntegrityError, transaction

from .models import LedgerEntry, Wallet


class InsufficientBalance(Exception):
    pass


def get_or_create_wallet(user) -> Wallet:
    wallet, _ = Wallet.objects.get_or_create(user=user)
    return wallet


def _post_entry(
    wallet: Wallet, entry_type: str, amount: int, *, allow_negative: bool = False, **kwargs
) -> LedgerEntry:
    """Write a ledger entry and update the cached balance atomically.

    Must be called inside transaction.atomic(). The wallet row is locked
    with select_for_update so concurrent debits can't overspend.
    """
    wallet = Wallet.objects.select_for_update().get(pk=wallet.pk)
    new_balance = wallet.balance_minor + amount
    if new_balance < 0 and not allow_negative:
        raise InsufficientBalance(
            f"Balance {wallet.balance_minor} cannot cover debit of {-amount}"
        )
    wallet.balance_minor = new_balance
    wallet.save(update_fields=["balance_minor", "updated_at"])
    return LedgerEntry.objects.create(
        wallet=wallet,
        entry_type=entry_type,
        amount_minor=amount,
        balance_after_minor=new_balance,
        **kwargs,
    )


def credit(
    user,
    amount_minor: int,
    *,
    entry_type: str = LedgerEntry.EntryType.TOPUP,
    reference_type: str,
    reference_id=None,
    idempotency_key: str | None = None,
    memo: str = "",
) -> tuple[LedgerEntry, bool]:
    """Credit a wallet. Returns (entry, created) — created=False on replay."""
    if reference_id is None:
        reference_id = uuid.uuid4()
    key = idempotency_key or f"{reference_type}:{reference_id}:{entry_type}"
    try:
        with transaction.atomic():
            wallet = get_or_create_wallet(user)
            entry = _post_entry(
                wallet,
                entry_type,
                amount_minor,
                reference_type=reference_type,
                reference_id=reference_id,
                idempotency_key=key,
                memo=memo,
            )
            return entry, True
    except IntegrityError:
        # Idempotent replay — fetch the original entry.
        return LedgerEntry.objects.get(idempotency_key=key), False


def debit(
    user,
    amount_minor: int,
    *,
    entry_type: str = LedgerEntry.EntryType.CALL_CHARGE,
    reference_type: str,
    reference_id=None,
    idempotency_key: str | None = None,
    memo: str = "",
    allow_negative: bool = False,
) -> tuple[LedgerEntry, bool]:
    """Debit a wallet. amount_minor must be positive; stored as negative."""
    if amount_minor <= 0:
        raise ValueError("debit amount must be positive")
    if reference_id is None:
        reference_id = uuid.uuid4()
    key = idempotency_key or f"{reference_type}:{reference_id}:{entry_type}"
    try:
        with transaction.atomic():
            wallet = get_or_create_wallet(user)
            wallet = Wallet.objects.select_for_update().get(pk=wallet.pk)
            if not allow_negative and wallet.balance_minor < amount_minor:
                raise InsufficientBalance(
                    f"Balance {wallet.balance_minor} < debit {amount_minor}"
                )
            entry = _post_entry(
                wallet,
                entry_type,
                -amount_minor,
                allow_negative=allow_negative,
                reference_type=reference_type,
                reference_id=reference_id,
                idempotency_key=key,
                memo=memo,
            )
            return entry, True
    except IntegrityError:
        return LedgerEntry.objects.get(idempotency_key=key), False


def balance_of(user) -> int:
    wallet = getattr(user, "wallet", None)
    return wallet.balance_minor if wallet else 0
